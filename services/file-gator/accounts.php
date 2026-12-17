<?php
// Prepares FileGator's private directory (/data) and sets the password of "admin". Other accounts are left alone.
$password = getenv('FILEGATOR_PASSWORD');
$file = '/data/users.json';
$owner = 33; // www-data, which FileGator runs as

function stop($message) { fwrite(STDERR, "file-gator: $message\n"); exit(1); }

if ($password === 'admin123' || strlen($password) < 8) stop('FILEGATOR_PASSWORD must have at least 8 characters, and not be the default one');
foreach (['/data', '/data/logs', '/data/sessions', '/data/tmp'] as $dir) {
    if (!is_dir($dir) && !mkdir($dir)) stop("can't create $dir");
    if (fileowner($dir) !== $owner) { chown($dir, $owner); chgrp($dir, $owner); }
}
chmod('/data', 0750);

$source = file_exists($file) ? $file : '/var/www/filegator/private/users.json.blank';
$users = json_decode(file_get_contents($source), true);
if (!is_array($users) || !$users) stop("$source is not a list of accounts. Fix it or move it away");

$changed = $source !== $file;
foreach ($users as &$user) {
    if ($user['username'] === 'admin' && !password_verify($password, $user['password'])) {
        $user['password'] = password_hash($password, PASSWORD_BCRYPT);
        $changed = true;
        echo "file-gator: password of admin set from FILEGATOR_PASSWORD\n";
    } elseif ($user['password'] !== '' && password_verify('admin123', $user['password'])) {
        echo "file-gator: WARNING: {$user['username']} uses the default password\n";
    }
}
unset($user);
if ($changed) {
    // Written next to it first, so a full disk can't leave an empty file.
    if (file_put_contents("$file.new", json_encode($users)) === false || !rename("$file.new", $file)) stop("can't write $file");
}
chown($file, $owner); chgrp($file, $owner); chmod($file, 0600);
