
<?php

function handleUploads(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    if ($action !== 'stand_upload_product_image') {
        return;
    }

    // Hanya akun penjual yang bisa upload.
    getOwnedStand($pdo, $user);

    $base64 = $input['image_base64'] ?? '';

    if (!is_string($base64) || $base64 === '') {
        fail('Gambar wajib dipilih.', 400);
    }

    // Maksimal ukuran file 5 MB.
    $maxSize = 5 * 1024 * 1024;

    if (strlen($base64) > 4 * ceil($maxSize / 3)) {
        fail('Ukuran gambar maksimal 5 MB.', 400);
    }

    $imageData = base64_decode($base64, true);

    if ($imageData === false) {
        fail('Data gambar tidak valid.', 400);
    }

    if (strlen($imageData) > $maxSize) {
        fail('Ukuran gambar maksimal 5 MB.', 400);
    }

    // Validasi isi gambar, bukan hanya nama file.
    $info = @getimagesizefromstring($imageData);

    if (!$info) {
        fail('File bukan gambar yang valid.', 400);
    }

    $allowedTypes = [
        IMAGETYPE_JPEG,
        IMAGETYPE_PNG,
        IMAGETYPE_WEBP
    ];

    if (!in_array($info[2], $allowedTypes, true)) {
        fail('Format gambar harus JPG, PNG atau WEBP.', 400);
    }

    if (
        $info[0] > 4000 ||
        $info[1] > 4000 ||
        $info[0] * $info[1] > 12000000
    ) {
        fail('Resolusi gambar terlalu besar.', 400);
    }

    // GD diperlukan untuk memproses ulang gambar.
    if (!function_exists('imagecreatefromstring')) {
        fail('Ekstensi PHP GD belum aktif.', 500);
    }

    $image = @imagecreatefromstring($imageData);

    if ($image === false) {
        fail('Gambar gagal diproses.', 400);
    }

    // Folder penyimpanan gambar.
    $directory = dirname(__DIR__) . '/uploads/products/';

    if (!is_dir($directory)) {
        if (!@mkdir($directory, 0755, true)) {
            imagedestroy($image);
            fail('Folder upload gagal dibuat.', 500);
        }
    }

    // Nama acak untuk menghindari bentrok file.
    $filename = bin2hex(random_bytes(24)) . '.jpg';

    $destination = $directory . $filename;

    // Simpan ulang sebagai JPEG.
    $saved = @imagejpeg($image, $destination, 85);

    imagedestroy($image);

    if (!$saved || !is_file($destination)) {
        fail('Gambar gagal disimpan.', 500);
    }

    // Alamat standar yang nanti disesuaikan Flutter
    // dengan alamat backend masing-masing perangkat.
    $imageUrl =
        'http://localhost/kantin_online/uploads/products/'
        . $filename;

    response([
        'filename' => $filename,
        'image_url' => $imageUrl
    ]);
}
