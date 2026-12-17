#!/usr/bin/env python3
"""Mealie : rayons de supermarché + découpage des ingrédients en français.

Se lance DANS le conteneur Mealie (aucune dépendance, Python standard) :

    task mealie-ingredients -- rayons
    task mealie-ingredients -- decouper --recettes slug-1 slug-2 --essai
    task mealie-ingredients -- decouper --tout
    task mealie-ingredients -- pluriels --essai
    task mealie-ingredients -- restaurer /app/data/backups/ingredients/AAAAMMJJ-HHMMSS

Commandes
  rayons     Transforme les étiquettes en rayons français (renomme/fusionne les
             étiquettes anglaises du seeder) et range la liste de courses dans
             l'ordre du magasin. Peut être relancé sans risque.
  decouper   Découpe chaque ligne d'ingrédient non découpée en
             quantité / unité / aliment / note, relie l'aliment à un aliment
             existant (ou le crée s'il n'existe vraiment pas) et corrige le rayon
             des aliments utilisés. Sauvegarde chaque recette (JSON) avant de la
             modifier. --essai = affiche le résultat sans rien écrire.
  pluriels   Pluriel = singulier pour les aliments jamais comptés à l'unité
             (« 2 gousses d'ail » au lieu de « 2 gousses ails »).
  restaurer  Remet les ingrédients sauvegardés par une exécution de decouper.

bin/mealie-ingredients l'envoie dans le conteneur et lui donne MEALIE_TOKEN (la valeur de MEALIE_KEY).
Autre variable : MEALIE_URL (défaut http://localhost:9000).
"""
import argparse
import datetime
import glob
import json
import os
import re
import sys
import unicodedata
import urllib.error
import urllib.request
import uuid

URL = os.environ.get("MEALIE_URL", "http://localhost:9000").rstrip("/")
TOKEN = os.environ.get("MEALIE_TOKEN", "")
BACKUP_ROOT = os.environ.get("MEALIE_BACKUP_DIR", "/app/data/backups/ingredients")


# --------------------------------------------------------------------------- API
class ApiError(Exception):
    pass


def api(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        URL + path, data=data, method=method,
        headers={"Authorization": "Bearer " + TOKEN,
                 "Content-Type": "application/json",
                 "Accept-Language": "fr-FR"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
    except urllib.error.HTTPError as e:
        raise ApiError(f"{method} {path} -> {e.code} {e.read().decode()[:400]}")
    return json.loads(raw) if raw else None


def get_all(path):
    sep = "&" if "?" in path else "?"
    return api("GET", f"{path}{sep}perPage=-1")["items"]


# ------------------------------------------------------------------ Normalisation
INVARIABLES = {"pois", "radis", "ananas", "anis", "jus", "mais", "cassis", "noix",
               "riz", "frais", "gras", "epais", "os", "dos", "couscous", "houmous",
               "brebis", "petits-pois", "gratis", "pastis", "tapas", "nems", "bras",
               "coulis", "pates", "doux", "roux", "faux", "prix", "paris", "corail", "chablis"}


def strip_accents(s):
    return "".join(c for c in unicodedata.normalize("NFD", s)
                   if unicodedata.category(c) != "Mn")


def norm(s):
    """Forme de comparaison : minuscules, sans accents, œ->oe, sans article initial."""
    s = s.lower().replace("’", "'").replace("œ", "oe").replace("æ", "ae")
    s = strip_accents(s)
    s = re.sub(r"\b([dl])' +", r"\1'", s)
    s = re.sub(r"\s+", " ", s).strip(" .,;:-")
    s = re.sub(r"^(de la |de l'|du |des |de |d'|la |le |les |l')", "", s)
    return s


def sing_word(w):
    base = strip_accents(w.lower())
    if len(w) <= 3 or base in INVARIABLES or base.split("'")[-1] in INVARIABLES:
        return w
    if base.endswith("eaux") or base in {"choux", "cailloux"}:
        return w[:-1]
    if base.endswith("s") and not base.endswith("ss"):
        return w[:-1]
    return w


def sing(s):
    return " ".join(sing_word(w) for w in s.split(" "))


# ------------------------------------------------------------------ Rayons
# (nom du rayon, couleur, étiquettes anglaises du seeder fusionnées dedans)
# L'ordre = l'ordre dans la liste de courses (parcours du magasin).
RAYONS = [
    ("Fruits & légumes", "#43a047", ["Fruits", "Berries", "Vegetables & Greens", "Mushrooms"]),
    ("Boulangerie & apéritif", "#c8963e", ["Bread & Salty Snacks", "Bread & Salty Snackssta"]),
    ("Boucherie & volaille", "#c62828", ["Meats", "Poultry"]),
    ("Poissonnerie", "#1e88e5", ["Fish", "Seafood & Seaweed"]),
    ("Crèmerie & œufs", "#fbc02d", ["Dairy & Eggs"]),
    ("Fromages", "#ffa000", ["Cheeses"]),
    ("Frais végétal & traiteur", "#7cb342", ["Dairy-Free & Meat Substitutes", "Pre-Made Doughs & Wrappers"]),
    ("Pâtes, riz & légumes secs", "#a1887f", ["Pasta", "Grains & Cereals", "Legumes"]),
    ("Conserves, soupes & bouillons", "#78909c", ["Canned Food", "Soups, Stews & Stocks"]),
    ("Produits du monde", "#ef6c00", []),
    ("Huiles, sauces & condiments", "#f4511e", ["Oils & Fats", "Dressings & Vinegars", "Condiments", "Sauces, Spreads & Dips"]),
    ("Épices & aromates", "#6d4c41", ["Herbs & Spices", "Seasonings & Spice Blends"]),
    ("Pâtisserie, sucre & fruits secs", "#ec407a", ["Baking", "Sugar & Sweeteners", "Nuts & Seeds"]),
    ("Épicerie sucrée", "#ad1457", ["Desserts & Sweet Snacks"]),
    ("Boissons", "#00acc1", ["Beverages", "Wine, Beer & Spirits"]),
    ("Diététique & compléments", "#7e57c2", ["Supplements & Extracts"]),
    ("Surgelés", "#64b5f6", []),
]

# Règles de rayon pour les aliments utilisés dans les recettes (testées dans l'ordre,
# sur le nom sans accents). Elles priment sur l'étiquette du seeder, souvent fausse.
REGLES_RAYON = [
    # Cas particuliers d'abord (sinon « vinaigre de riz » irait avec le riz…)
    ("Huiles, sauces & condiments", r"vinaigre|capres?|bechamel"),
    ("Boissons", r"jus d'orange|jus de pomme|(?<!d')eau"),
    ("Pâtisserie, sucre & fruits secs", r"raisins? (de corinthe|secs?)|(?<!huile d')arachides?|cacahuetes?"),
    ("Fromages", r"crottins?"),
    ("Épices & aromates", r"melange \d+ baies?|baies? roses?"),
    ("Produits du monde", r"lait de coco|creme de coco|nuoc|pate de curry|nouilles? chinoises?|galanga|vermicelles? de riz|sauce (soja|huitre|sriracha|teriyaki|hoisin)|tortillas?|galettes? de riz|miso|mirin|gochujang|tahini|garam"),
    ("Conserves, soupes & bouillons", r"bouillon|pulpe de tomates?|tomates? (concassees?|pelees?)|concentre de tomates?|coulis de tomates?|haricots? rouges?|pois chiches?|mais doux|mais|en boite"),
    ("Crèmerie & œufs", r"lait|beurre|creme|yaourts?|oeufs?|fromage blanc|petits? suisses?"),
    ("Fromages", r"fromages?|feta|parmesan|mozzarella|comte|emmental|gruyere|chevre|ricotta|mascarpone|reblochon|raclette|roquefort|cheddar|burrata|halloumi|pecorino|brie|camembert"),
    ("Boucherie & volaille", r"boeuf|veau|porc|poulet|dinde|canard|agneau|lardons?|jambon|saucisses?|chorizo|bacon|pancetta|viande|kefta|merguez|bavette|steaks?|escalopes?|magret|lapin|chipolatas?|rosbif"),
    ("Poissonnerie", r"saumon|thon|cabillaud|lieu|crevettes?|moules?|calamars?|poissons?|colin|truite|sardines?|merlu|dorade|maquereaux?|saint-jacques|crabe|surimi|anchois"),
    ("Frais végétal & traiteur", r"tofu|tempeh|seitan|pate (feuilletee|brisee|sablee|a pizza)|feuilles? de brick|gnocchis?"),
    ("Pâtes, riz & légumes secs", r"pates|spaghettis?|tagliatelles?|penne|fusillis?|coquillettes|lasagnes?|nouilles|vermicelles?|riz|quinoa|semoule|boulgour|crozets?|lentilles?|pois casses|polenta|flocons? d'avoine"),
    ("Épices & aromates", r"sel|poivre|cumin|curry|chili|paprika|cannelle|muscade|piment d'espelette|curcuma|herbes? de provence|thym|laurier|origan|ras el hanout|massala|clous? de girofle|cardamome|badiane|safran|cayenne|quatre[- ]epices|sumac|zaatar"),
    ("Huiles, sauces & condiments", r"huiles?|vinaigre|moutarde|sauces?|ketchup|mayonnaise|cornichons?|capres|olives?|pesto|tabasco|harissa|worcestershire"),
    ("Pâtisserie, sucre & fruits secs", r"farine|sucre|levure|chocolat|maizena|fecule|vanille|miel|amandes?|noix|noisettes?|pignons?|cajou|pistaches?|sesame|raisins? secs?|cacao|sirop|bicarbonate|graines?|dattes?|pruneaux?"),
    ("Boissons", r"vin|bieres?|cognac|rhum|whisky|porto|calvados|cidre|armagnac|liqueur"),
    ("Fruits & légumes", r"carottes?|courgettes?|poivrons?|tomates?|oignons?|ail|echalotes?|pommes? de terre|potimarrons?|courges?|butternut|citrons?|limes?|avocats?|concombres?|gingembre|piments?|champignons?|salades?|laitue|roquette|epinards?|choux?|brocolis?|haricots? verts?|poireaux?|celeri|aubergines?|pommes?|poires?|bananes?|oranges?|fraises?|framboises?|mangues?|ananas|radis|navets?|betteraves?|patates? douces?|petits? pois|fenouil|persil|coriandre|ciboulette|basilic|menthe|aneth|estragon|cerfeuil|citronnelle|pousses? de soja|germes? de soja|mache|frisee|endives?|artichauts?|asperges?|melons?|kiwis?|raisins?|cerises?|peches?|abricots?|prunes?|figues?|cebettes?|chataignes?|herbes?|haricots?( plats?)?"),
]
REGLES_RAYON = [(n, re.compile(r"\b(" + rx + r")\b")) for n, rx in REGLES_RAYON]


def rayon_pour(nom_aliment):
    n = norm(nom_aliment)
    for rayon, rx in REGLES_RAYON:
        if rx.search(n):
            return rayon
    return None


def cmd_rayons(args):
    labels = get_all("/api/groups/labels")
    by_name = {l["name"]: l for l in labels}
    for nom, couleur, anciens in RAYONS:
        cible = by_name.get(nom)
        sources = [by_name[a] for a in anciens if a in by_name]
        if cible is None and sources:
            first = sources.pop(0)
            print(f"  renomme  « {first['name']} » -> « {nom} »")
            if not args.essai:
                cible = api("PUT", f"/api/groups/labels/{first['id']}",
                            {**first, "name": nom, "color": couleur})
            else:
                cible = {**first, "name": nom}
        elif cible is None:
            print(f"  crée     « {nom} »")
            if not args.essai:
                cible = api("POST", "/api/groups/labels", {"name": nom, "color": couleur})
            else:
                cible = {"id": "?", "name": nom}
        elif cible.get("color") != couleur and not args.essai:
            api("PUT", f"/api/groups/labels/{cible['id']}", {**cible, "color": couleur})
        for s in sources:
            print(f"  fusionne « {s['name']} » -> « {nom} »")
            if not args.essai:
                api("POST", "/api/groups/labels/merge", {"fromId": s["id"], "toId": cible["id"]})
        by_name[nom] = cible

    # Ordre des rayons dans chaque liste de courses
    ordre = {nom: i for i, (nom, _, _) in enumerate(RAYONS)}
    for lst in get_all("/api/households/shopping/lists"):
        full = api("GET", f"/api/households/shopping/lists/{lst['id']}")
        settings = full.get("labelSettings") or []
        settings.sort(key=lambda s: (ordre.get(s["label"]["name"], 999), s.get("position", 0)))
        body = [{"shoppingListId": lst["id"], "labelId": s["labelId"], "position": i, "id": s["id"]}
                for i, s in enumerate(settings)]
        print(f"  liste « {lst['name']} » : {len(body)} rayons rangés dans l'ordre du magasin")
        if not args.essai and body:
            api("PUT", f"/api/households/shopping/lists/{lst['id']}/label-settings", body)
    # Rayon de chaque aliment utilisé dans les recettes
    if not args.essai:
        cat = Catalogue(False)
        utilises = {}
        for r in get_all("/api/recipes"):
            for i in api("GET", f"/api/recipes/{r['slug']}").get("recipeIngredient") or []:
                if i.get("food"):
                    utilises[i["food"]["id"]] = i["food"]["name"]
        par_id = {f["id"]: f for f in cat.foods}
        sans = []
        for fid in utilises:
            f = par_id.get(fid)
            if f:
                cat.corrige_rayon(f)
                if not f.get("labelId"):
                    sans.append(f["name"])
        print(f"  {len(utilises)} aliments utilisés ; rayons corrigés ({len(cat.rayons_changes)}) :",
              "; ".join(f"{n}: {a} → {b}" for n, a, b in cat.rayons_changes) or "aucun")
        print("  sans rayon :", ", ".join(sorted(sans)) or "aucun")
    print("Rayons OK." if not args.essai else "(essai : rien n'a été modifié)")


# ------------------------------------------------------------------ Unités
# Unité canonique -> (pluriel, abréviation, formes reconnues). Créée si absente
# (seulement si on la rencontre). MESURES = pas besoin de « de » derrière.
UNITES = {
    "gramme": ("grammes", "g", ["g", "gr", "grs", "grammes"]),
    "kilogramme": ("kilogrammes", "kg", ["kg", "kgs", "kilo", "kilos"]),
    "milligramme": ("milligrammes", "mg", ["mg"]),
    "litre": ("litres", "L", ["l", "litres"]),
    "décilitre": ("décilitres", "dl", ["dl"]),
    "centilitre": ("centilitres", "cL", ["cl"]),
    "millilitre": ("millilitres", "ml", ["ml"]),
    "cuillère à soupe": ("cuillères à soupe", "càs", ["c. à soupe", "c. a soupe", "c.à.s", "c.a.s", "càs", "cas", "cs", "cuillerée à soupe", "cuillerées à soupe", "cuil. à soupe"]),
    "cuillère à café": ("cuillères à café", "càc", ["c. à café", "c. a cafe", "c.à.c", "c.a.c", "càc", "cac", "cc", "cuillerée à café", "cuillerées à café", "cuil. à café"]),
    "cuillère": ("cuillères", "", ["cuillerée", "cuillerées"]),
    "pincée": ("pincées", "", []), "botte": ("bottes", "", []), "boîte": ("boîtes", "", []),
    "paquet": ("paquets", "", []), "gousse": ("gousses", "", []), "tasse": ("tasses", "", []),
    "goutte": ("gouttes", "", []),
    "cube": ("cubes", "", []), "bloc": ("blocs", "", []), "noisette": ("noisettes", "", []),
    "pointe": ("pointes", "", []), "tranche": ("tranches", "", []), "pavé": ("pavés", "", []),
    "verre": ("verres", "", []), "poignée": ("poignées", "", []), "filet": ("filets", "", []),
    "brin": ("brins", "", []), "feuille": ("feuilles", "", []), "sachet": ("sachets", "", []),
    "pot": ("pots", "", []), "bocal": ("bocaux", "", []), "barquette": ("barquettes", "", []),
    "tige": ("tiges", "", []), "branche": ("branches", "", []), "morceau": ("morceaux", "", []),
    "zeste": ("zestes", "", []), "bouquet": ("bouquets", "", []), "rouleau": ("rouleaux", "", []),
    "tablette": ("tablettes", "", []), "carré": ("carrés", "", []), "bâton": ("bâtons", "", []),
    "brique": ("briques", "", []), "boule": ("boules", "", []), "rondelle": ("rondelles", "", []),
    "trait": ("traits", "", []), "bol": ("bols", "", []), "dose": ("doses", "", []),
}
MESURES = {"gramme", "kilogramme", "milligramme", "litre", "décilitre", "centilitre",
           "millilitre", "cuillère à soupe", "cuillère à café"}

# Synonymes (forme sans accents -> aliment existant) pour éviter les doublons.
SYNONYMES = {"muscade": "noix de muscade", "boeuf hache": "bœuf haché"}
SYNONYMES = {k: norm(v) for k, v in SYNONYMES.items()}

# ------------------------------------------------------------------ Découpage
FRACTIONS = {"½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1 / 3, "⅔": 2 / 3, "⅛": 0.125}
NUM = r"(?:\d+\s+\d+/\d+|\d+(?:[.,]\d+)?(?:/\d+)?|[½¼¾⅓⅔⅛])"
RE_QTE = re.compile(rf"^\s*({NUM})(?:\s*(?:-|à|a)\s*({NUM}))?\s*(.*)$", re.S)
RE_UN = re.compile(r"^\s*(une?)\s+(.*)$", re.I | re.S)
TAILLES = {"gros", "grosse", "grosses", "petit", "petite", "petits", "petites", "belle",
           "belles", "beau", "beaux", "bon", "bonne", "bons", "bonnes", "grand", "grande",
           "grands", "grandes", "demi"}
LIAISONS = {"de", "d'", "des", "du"}
# Fin de la partie « aliment » : tout ce qui suit va dans la note.
FIN_PHRASE = {"ou", "et", "et/ou", "pour", "avec", "sans", "soit", "+", "type", "environ",
              "voire", "comme", "selon", "chacun", "chacune"}
FIN_COEUR = FIN_PHRASE | {"aux", "au", "en", "tres", "bien", "tous", "toutes",
                          "finement", "grossierement", "facultatif", "bio", "nature",
                          "extra", "tiede", "deja", "plutot", "taille", "votre", "vos", "gout"}
RE_DESCRIPTIF = re.compile(
    r"^(frais|fraiche|surgele|egoutte|lave|coupe|emince|cisele|rape|hache|monde|decortique|"
    r"pele|epepine|cuit|cru|moulu|entier|entiere|mur|froid|chaud|ramolli|fondu|battu|tranche|"
    r"decoupe|ecrase|presse|epluche|rince|mixe|concasse|liquide|epais|epaisse|leger|legere|"
    r"ferme|moyen|moyenne|denoyaute|vert|verte|rouge|jaune|blanc|blanche|noir|noire|violet|"
    r"violette|mi-cuit|nouveau|nouvelle)(e|es|s)?$")
DEMI = {"demi", "demis", "demie", "demies", "moitie", "moities"}


def to_float(s):
    s = s.strip().replace(",", ".")
    if s in FRACTIONS:
        return FRACTIONS[s]
    m = re.match(r"^(\d+)\s+(\d+)/(\d+)$", s)
    if m:
        return int(m[1]) + int(m[2]) / int(m[3])
    if "/" in s:
        a, b = s.split("/")
        return float(a) / float(b) if float(b) else float(a)
    return float(s)


def fmt_num(x):
    return str(int(x)) if x == int(x) else str(round(x, 3))


def recolle(tokens):
    return re.sub(r"\b([dlDL])' ", r"\1'", " ".join(tokens)).strip()


class Catalogue:
    """Index des aliments et unités existants, + création contrôlée."""

    def __init__(self, essai):
        self.essai = essai
        self.foods = [f for f in get_all("/api/foods") if (f.get("name") or "").strip()]
        self.units = get_all("/api/units")
        self.labels = {l["name"]: l for l in get_all("/api/groups/labels")}
        self.food_idx, self.unit_idx = {}, {}
        for f in self.foods:
            self._index_food(f)
        for u in self.units:
            self._index_unit(u)
        self.nouveaux_aliments, self.nouvelles_unites, self.rayons_changes = [], [], []

    # -- aliments
    @staticmethod
    def _qualite(f):
        n = f["name"].lower()
        return (0 if f.get("label") or f.get("labelId") else 1,
                1 if re.match(r"^(de |d'|d’|des |du )", n) else 0,
                -(f.get("recipeCount") or 0), len(n))

    def _index_food(self, f):
        formes = [(f["name"], 0), (f.get("pluralName") or "", 1)]
        formes += [(a.get("name", ""), 1) for a in f.get("aliases") or []]
        for txt, prio in formes:
            if not txt.strip():
                continue
            for key, p in ((norm(txt), prio), (sing(norm(txt)), 2)):
                cur = self.food_idx.get(key)
                if cur is None or (p, self._qualite(f)) < (cur[0], self._qualite(cur[1])):
                    self.food_idx[key] = (p, f)

    def cherche_food(self, phrase):
        k = norm(phrase)
        k = SYNONYMES.get(k, SYNONYMES.get(sing(k), k))
        hit = self.food_idx.get(k) or self.food_idx.get(sing(k))
        return hit[1] if hit else None

    def cree_food(self, nom, pluriel):
        existant = self.cherche_food(nom) or self.cherche_food(pluriel)
        if existant:
            return existant
        body = {"name": nom, "pluralName": pluriel if pluriel != nom else None}
        rayon = rayon_pour(nom)
        if rayon and rayon in self.labels:
            body["labelId"] = self.labels[rayon]["id"]
        if self.essai:
            f = {**body, "id": None, "label": self.labels.get(rayon)}
        else:
            f = api("POST", "/api/foods", body)
        self.foods.append(f)
        self._index_food(f)
        self.nouveaux_aliments.append(f)
        return f

    def corrige_rayon(self, f):
        rayon = rayon_pour(f["name"])
        if not rayon or rayon not in self.labels:
            return
        lab = self.labels[rayon]
        if f.get("labelId") == lab["id"] or (f.get("label") or {}).get("id") == lab["id"]:
            return
        ancien = (f.get("label") or {}).get("name") or "aucun"
        self.rayons_changes.append((f["name"], ancien, rayon))
        if not self.essai and f.get("id"):
            full = api("GET", f"/api/foods/{f['id']}")
            full["labelId"] = lab["id"]
            full.pop("label", None)
            api("PUT", f"/api/foods/{f['id']}", full)
        f["labelId"], f["label"] = lab["id"], lab

    # -- unités
    def _index_unit(self, u):
        formes = [u["name"], u.get("pluralName") or "", u.get("abbreviation") or "",
                  u.get("pluralAbbreviation") or ""] + [a.get("name", "") for a in u.get("aliases") or []]
        canon = next((c for c, (pl, ab, al) in UNITES.items()
                      if norm(c) in {norm(x) for x in formes if x}), None)
        if canon:
            pl, ab, al = UNITES[canon]
            formes += [canon, pl, ab] + al
        for txt in formes:
            if txt and txt.strip():
                self.unit_idx.setdefault(norm(txt), u)
                u.setdefault("_canon", canon or u["name"])

    def unite_connue(self, phrase):
        """Renvoie (unité, canon) si la phrase est une unité connue ou prévue."""
        k = norm(phrase)
        if not k:
            return None
        if k in self.unit_idx:
            u = self.unit_idx[k]
            return u, u.get("_canon", u["name"])
        for canon, (pl, ab, al) in UNITES.items():
            if k in {norm(x) for x in [canon, pl, ab] + al if x}:
                return None, canon  # prévue mais pas encore dans Mealie
        return None

    def unite(self, canon):
        k = norm(canon)
        if k in self.unit_idx:
            return self.unit_idx[k]
        pl, ab, al = UNITES[canon]
        body = {"name": canon, "pluralName": pl, "abbreviation": ab,
                "pluralAbbreviation": ab, "useAbbreviation": False, "fraction": True}
        u = body | {"id": None} if self.essai else api("POST", "/api/units", body)
        self.units.append(u)
        self._index_unit(u)
        self.nouvelles_unites.append(u)
        return u


def decoupe(ligne, cat):
    """Une ligne de texte -> dict(quantity, unit, food, note, nouveau)."""
    texte = re.sub(r"\s+", " ", ligne.replace("’", "'")).strip()
    note_avant, qte = [], 0.0

    m = RE_QTE.match(texte)
    if m:
        qte = to_float(m[1])
        if m[2]:
            note_avant.append(f"{m[1]} à {m[2]}")
        texte = m[3]
    else:
        m = RE_UN.match(texte)
        if m and not re.match(r"^\s*(des?|d')\b", m[2]):
            qte, texte = 1.0, m[2]

    # « 1 briques (200 ml) de lait de coco » : la parenthèse va dans la note
    m = re.match(r"^(\S+(?: \S+)?) (\([^)]*\)) ((?:de|d')\b.*)$", texte)
    if m:
        note_avant.append(m[2])
        texte = f"{m[1]} {m[3]}"
    # Partie principale / reste (après la première virgule ou parenthèse)
    m = re.search(r"[,(;]", texte)
    principal, reste = (texte[:m.start()], texte[m.start():].lstrip(", ")) if m else (texte, "")
    m = re.search(r"\b(du|au) moulin\b", principal, re.I)
    if m:  # « poivre du moulin » -> aliment poivre, note « du moulin »
        note_avant.append(m[0])
        principal = principal[:m.start()] + principal[m.end():]
    principal = re.sub(r"\b([dDlL])' *", r"\1' ", principal)
    toks = principal.split()

    while toks and strip_accents(toks[0].lower()) in TAILLES | DEMI:
        t = toks.pop(0)
        if strip_accents(t.lower()) in DEMI:  # « 1 demi poivron » -> 0,5 poivron
            qte = (qte or 1.0) * 0.5
            if toks and toks[0].lower() in LIAISONS:
                toks.pop(0)
        else:
            note_avant.append(t)

    # Unité (jusqu'à 4 mots), puis « de / d' »
    unit = None
    for k in range(min(4, len(toks)), 0, -1):
        found = cat.unite_connue(" ".join(toks[:k]))
        if not found:
            continue
        _, canon = found
        suit_de = len(toks) > k and toks[k].lower() in LIAISONS
        if canon in MESURES or suit_de:
            unit = cat.unite(canon)
            toks = toks[k:]
            break
    while toks and toks[0].lower() in LIAISONS:
        toks.pop(0)
    # « boîtes de 400 g de pois chiches » : le « 400 g » va dans la note
    if len(toks) > 2 and re.fullmatch(NUM, toks[0]) and cat.unite_connue(toks[1]) \
            and toks[2].lower() in LIAISONS:
        note_avant.append(f"{toks[0]} {toks[1]}")
        toks = toks[3:]

    # Aliment. n_phrase : fin de l'expression (avant « ou », « et »…) ;
    # n_coeur : fin du nom « nu » (avant « frais », « coupé », « en »…).
    n_phrase = next((i for i, t in enumerate(toks) if norm(t) in FIN_PHRASE), len(toks))
    n_coeur = next((i for i, t in enumerate(toks[:n_phrase])
                    if norm(t) in FIN_COEUR or (i > 0 and RE_DESCRIPTIF.match(norm(t)))), n_phrase)
    while n_coeur > 0 and toks[n_coeur - 1].lower() in LIAISONS:
        n_coeur -= 1
    food, nouveau, n_pris = None, False, 0
    # On cherche la plus longue expression connue. « persil plat » -> persil + note
    # « plat » ; mais « huile d'arachide » (X de Y) est un produit distinct.
    for k in range(n_phrase, 0, -1):
        if toks[k - 1].lower() in LIAISONS:
            continue
        f = cat.cherche_food(recolle(toks[:k]))
        if f:
            if not (k < n_coeur and toks[k].lower() in LIAISONS):
                food, n_pris = f, k
            break
    if food is None and n_coeur > 0:
        coeur = recolle(toks[:n_coeur]).lower()
        if len(norm(coeur)) >= 2 and not re.fullmatch(r"[\d\W]+", coeur):
            food = cat.cree_food(sing(coeur), coeur)
            nouveau = food in cat.nouveaux_aliments
            n_pris = n_coeur

    note = " ".join(x for x in [" ".join(note_avant), recolle(toks[n_pris:]), reste] if x).strip(" ,")
    if food is None and not unit:
        note, qte = ligne.strip(), 0.0  # rien reconnu : on laisse la ligne telle quelle
    return {"quantity": qte, "unit": unit, "food": food, "note": note, "nouveau": nouveau}


def separe(texte):
    """« sel et poivre » -> ["sel", "poivre"] : une ligne ne porte qu'un aliment."""
    m = re.fullmatch(r"\s*(sel|poivre)\s*(?:,|\bet\b|&|/)\s*(sel|poivre)\b(.*)", texte, re.I | re.S)
    if m and m[1].lower() != m[2].lower():
        return [m[1], (m[2] + m[3]).strip()]
    return [texte]


def ref(obj):
    return {"id": obj["id"], "name": obj["name"]} if obj and obj.get("id") else None


def cmd_decouper(args):
    cat = Catalogue(args.essai)
    if not args.essai and not any(r[0] in cat.labels for r in RAYONS):
        print("⚠ Les rayons n'existent pas encore : lancez d'abord la commande « rayons ».")
    recettes = get_all("/api/recipes?orderBy=name&orderDirection=asc")
    if args.recettes:
        voulu = set(args.recettes)
        recettes = [r for r in recettes if r["slug"] in voulu]
        manquants = voulu - {r["slug"] for r in recettes}
        if manquants:
            sys.exit(f"Recettes introuvables : {', '.join(sorted(manquants))}")
    elif not args.tout:
        sys.exit("Précisez --recettes <slug…> ou --tout (ajoutez --essai pour tester).")

    run = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    dossier = os.path.join(BACKUP_ROOT, run)
    faites = 0
    for r in recettes:
        if args.limite and faites >= args.limite:
            break
        full = api("GET", f"/api/recipes/{r['slug']}")
        ings = full.get("recipeIngredient") or []
        def source(i):
            """Texte à découper, ou None si la ligne doit rester telle quelle."""
            if i.get("title"):
                return None
            if not i.get("food"):
                return (i.get("note") or "").strip() or (i.get("originalText") or "").strip() or None
            # Ligne déjà reliée : seulement avec --force ET si le texte d'origine existe
            return (i.get("originalText") or "").strip() or None if args.force else None

        if not any(source(i) for i in ings):
            continue
        faites += 1
        print(f"\n=== {full['name']}  ({r['slug']})")
        nouveaux = []
        for ing in ings:
            texte = source(ing)
            if not texte:
                nouveaux.append(ing)
                continue
            morceaux = separe(texte)
            for k, morceau in enumerate(morceaux):
                d = decoupe(morceau, cat)
                if d["food"]:
                    cat.corrige_rayon(d["food"])
                base = ing if k == 0 else {**ing, "referenceId": str(uuid.uuid4())}
                # Ligne coupée : chaque morceau garde son propre texte d'origine
                origine = morceau if len(morceaux) > 1 else (ing.get("originalText") or texte)
                nouveaux.append({**base, "quantity": d["quantity"], "unit": ref(d["unit"]),
                                 "food": ref(d["food"]), "note": d["note"], "originalText": origine})
                u = d["unit"]["name"] if d["unit"] else ""
                fn = d["food"]["name"] + (" [NOUVEAU]" if d["nouveau"] else "") if d["food"] else "—"
                ray = ((d["food"] or {}).get("label") or {}).get("name") or "sans rayon"
                q = fmt_num(d["quantity"]) if d["quantity"] else ""
                print(f"  {morceau[:55]:55} → {q:>5} | {u:16} | {fn:28} | {ray:22} | {d['note']}")
        if args.essai:
            continue
        os.makedirs(dossier, exist_ok=True)
        with open(os.path.join(dossier, f"{r['slug']}.json"), "w") as fh:
            json.dump(full, fh, ensure_ascii=False, indent=1)
        api("PATCH", f"/api/recipes/{r['slug']}", {"recipeIngredient": nouveaux})

    print(f"\n{faites} recette(s) traitée(s).")
    if cat.nouvelles_unites:
        print("Unités créées :", ", ".join(u["name"] for u in cat.nouvelles_unites))
    if cat.nouveaux_aliments:
        print("Aliments créés :", ", ".join(
            f"{f['name']} ({(f.get('label') or {}).get('name') or 'sans rayon'})" for f in cat.nouveaux_aliments))
    if cat.rayons_changes:
        print("Rayons corrigés :", "; ".join(f"{n}: {a} → {b}" for n, a, b in cat.rayons_changes))
    if args.essai:
        print("(essai : rien n'a été modifié)")
    elif faites:
        print(f"Sauvegarde des recettes avant modification : {dossier}")


# Aliments qui se disent au pluriel même pesés (« 200 g d'épinards »).
PLURIEL_GARDE = {norm(x) for x in ["épinard", "spaghetti", "amande", "arachide",
                                   "coquille Saint-Jacques", "lentille", "crevette",
                                   "pois chiche", "champignon", "haricot vert", "pignon"]}


def cmd_pluriels(args):
    """Pluriel = singulier pour les aliments « non comptables ».

    Mealie met l'aliment au pluriel dès que la quantité dépasse 1 : « 2 gousses
    ails ». On regarde le texte d'origine des recettes : « 2 gousses d'ail »
    -> singulier ; « 100 g de crevettes » -> on garde le pluriel. Sans texte
    d'origine : singulier si l'aliment n'est jamais compté à l'unité."""
    compte, vus, pl_vu, sg_vu = set(), set(), set(), set()
    lignes = []
    for r in get_all("/api/recipes"):
        for i in api("GET", f"/api/recipes/{r['slug']}").get("recipeIngredient") or []:
            if i.get("food"):
                lignes.append(i)
    foods = {}
    for i in lignes:
        fid = i["food"]["id"]
        vus.add(fid)
        if fid not in foods:
            foods[fid] = api("GET", f"/api/foods/{fid}")
        f = foods[fid]
        if not i.get("unit") and (i.get("quantity") or 0) > 0:
            compte.add(fid)  # ex. « 2 oignons » : on garde le pluriel
        txt = " " + norm(i.get("originalText") or "").replace("'", " ") + " "
        pl = norm(f.get("pluralName") or "").replace("'", " ")
        sg = norm(f["name"]).replace("'", " ")
        if pl and pl != sg and f" {pl} " in txt:
            pl_vu.add(fid)
        elif (i.get("quantity") or 0) > 1 and f" {sg} " in txt:
            sg_vu.add(fid)
    changes = []
    # Texte au singulier avec quantité > 1 (« 3 gousses d'ail ») : le texte décide.
    for fid in sorted((vus - compte - pl_vu) | (sg_vu - pl_vu)):
        f = foods[fid]
        if norm(f["name"]) in PLURIEL_GARDE:
            continue
        if f.get("pluralName") and f["pluralName"] != f["name"]:
            changes.append(f"{f['pluralName']} → {f['name']}" + ("" if fid in sg_vu else " (sans texte d'origine)"))
            if not args.essai:
                f["pluralName"] = f["name"]
                f.pop("label", None)
                api("PUT", f"/api/foods/{fid}", f)
    print(f"{len(vus)} aliments utilisés ; pluriel gardé pour {len(compte | pl_vu)} "
          f"(comptés à l'unité ou écrits au pluriel dans les recettes).")
    print(f"Pluriels ramenés au singulier ({len(changes)}) :", "; ".join(changes) or "aucun")
    if args.essai:
        print("(essai : rien n'a été modifié)")


def cmd_restaurer(args):
    fichiers = sorted(glob.glob(os.path.join(args.dossier, "*.json")))
    if not fichiers:
        sys.exit(f"Aucune sauvegarde dans {args.dossier}")
    for fn in fichiers:
        with open(fn) as fh:
            full = json.load(fh)
        api("PATCH", f"/api/recipes/{full['slug']}", {"recipeIngredient": full["recipeIngredient"]})
        print("restaurée :", full["slug"])


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("rayons")
    s.add_argument("--essai", action="store_true", help="montrer sans modifier")
    s = sub.add_parser("decouper")
    s.add_argument("--recettes", nargs="+", metavar="SLUG")
    s.add_argument("--tout", action="store_true", help="toutes les recettes")
    s.add_argument("--limite", type=int, default=0, help="nombre max de recettes")
    s.add_argument("--force", action="store_true", help="redécoupe aussi les lignes déjà reliées")
    s.add_argument("--essai", action="store_true", help="montrer sans modifier")
    s = sub.add_parser("pluriels")
    s.add_argument("--essai", action="store_true", help="montrer sans modifier")
    s = sub.add_parser("restaurer")
    s.add_argument("dossier")
    args = p.parse_args()
    if not TOKEN:
        sys.exit("MEALIE_TOKEN manquant : lancez-le avec « task mealie-ingredients ».")
    try:
        {"rayons": cmd_rayons, "decouper": cmd_decouper, "pluriels": cmd_pluriels, "restaurer": cmd_restaurer}[args.cmd](args)
    except ApiError as e:
        sys.exit(f"Erreur API : {e}")


if __name__ == "__main__":
    main()
