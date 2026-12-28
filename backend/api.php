<?php

header('Content-Type: application/json');
header('X-Kantin-Api-Version: firebase-signin-1');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Content-Type, Authorization, ngrok-skip-browser-warning, ngrok-skip-browser-warning');
header('Access-Control-Allow-Methods: POST, OPTIONS');

date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function response($data = null) {
    echo json_encode([
        'success' => true,
        'data' => $data
    ]);
    exit;
}

function fail($message, $status = 400) {
    http_response_code($status);

    echo json_encode([
        'success' => false,
        'message' => $message
    ]);
    exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    fail('Method not allowed', 405);
}

// Konfigurasi database MySQL
$host = getenv('DB_HOST') ?: '127.0.0.1';
$port = getenv('DB_PORT') ?: '3306';
$dbname = 'kantin_online';
$username = getenv('DB_USER') ?: 'root';
$password = getenv('DB_PASS') ?: '';

try {
    $pdo = new PDO(
        "mysql:host=$host;port=$port;dbname=$dbname;charset=utf8mb4",
        $username,
        $password,
        [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false
        ]
    );

} catch (PDOException $e) {
    fail('Koneksi database gagal', 500);
}

function query($sql, $params = []) {
    global $pdo;

    $stmt = $pdo->prepare($sql);
    $stmt->execute($params);

    return $stmt;
}

function adminOnly($user) {
    if ($user['role'] !== 'admin') {
        fail('Akses ditolak', 403);
    }
}

$input = json_decode(
    file_get_contents('php://input'),
    true
);

if (!is_array($input)) {
    fail('Data tidak valid');
}

$action = $input['action'] ?? '';

try {

    // MIDTRANS WEBHOOK
    require_once __DIR__ . '/modules/payments.php';
    require_once __DIR__ . '/modules/orders.php';

    if (($_GET['midtrans_webhook'] ?? '') === '1') {
        handleMidtransWebhook($pdo, $input);
    }

    // =========================
    // LOGIN
    // =========================

    if ($action === 'login') {

        $user = query(
            'SELECT * FROM users WHERE username = ?',
            [trim($input['username'] ?? '')]
        )->fetch();

        if (!$user || !password_verify(
            $input['password'] ?? '',
            $user['password']
        )) {
            fail('Username atau password salah', 401);
        }

        $token = bin2hex(random_bytes(32));

        query(
            'UPDATE users
             SET token_hash = ?,
                 token_expires = DATE_ADD(NOW(), INTERVAL 1 DAY)
             WHERE id = ?',
            [
                hash('sha256', $token),
                $user['id']
            ]
        );

        response([
            'id' => (int) $user['id'],
            'name' => $user['name'],
            'username' => $user['username'],
            'role' => $user['role'],
            'token' => $token
        ]);
    }


    if ($action === 'register') {

        header('Content-Type: application/json; charset=utf-8');

        function registerResponse($success, $message, $status = 200) {
            http_response_code($status);

            echo json_encode([
                'success' => $success,
                'message' => $message,
                'error' => $success ? null : $message,
                'data' => null
            ]);

            exit;
        }

        foreach (['name', 'email', 'username', 'password'] as $field) {
            if (!isset($input[$field]) || !is_string($input[$field])) {
                registerResponse(
                    false,
                    'Semua data wajib diisi.',
                    400
                );
            }
        }

        $name = trim($input['name']);
        $email = strtolower(trim($input['email']));
        $username = trim($input['username']);
        $password = $input['password'];

        if (
            empty($name) ||
            empty($email) ||
            empty($username) ||
            $password === ''
        ) {
            registerResponse(
                false,
                'Semua data wajib diisi.',
                400
            );
        }

        if (strlen($name) > 100) {
            registerResponse(
                false,
                'Nama terlalu panjang.',
                400
            );
        }

        if (
            strlen($email) > 191 ||
            !filter_var($email, FILTER_VALIDATE_EMAIL)
        ) {
            registerResponse(
                false,
                'Email tidak valid.',
                400
            );
        }

        if (!preg_match('/^[a-zA-Z0-9_]{4,50}$/', $username)) {
            registerResponse(
                false,
                'Username harus terdiri dari 4-50 huruf, angka atau underscore.',
                400
            );
        }

        if (
            strlen($password) < 8 ||
            strlen($password) > 72 ||
            strpos($password, "\0") !== false
        ) {
            registerResponse(
                false,
                'Password harus minimal 8 karakter dan maksimal 72 byte.',
                400
            );
        }

        try {
            // Cek apakah username atau email sudah digunakan.
            $check = $pdo->prepare("
                SELECT id
                FROM users
                WHERE username = ? OR email = ?
                LIMIT 1
            ");

            $check->execute([
                $username,
                $email
            ]);

            if ($check->fetch()) {
                registerResponse(
                    false,
                    'Username atau email sudah terdaftar.',
                    409
                );
            }

            // Password disimpan dalam bentuk hash.
            $hashedPassword = password_hash(
                $password,
                PASSWORD_DEFAULT
            );

            // Akun yang mendaftar selalu menjadi mahasiswa.
            $stmt = $pdo->prepare("
                INSERT INTO users (
                    name,
                    email,
                    username,
                    password,
                    role
                )
                VALUES (?, ?, ?, ?, 'mahasiswa')
            ");

            $stmt->execute([
                $name,
                $email,
                $username,
                $hashedPassword
            ]);

            registerResponse(
                true,
                'Pendaftaran berhasil.',
                201
            );

        } catch (PDOException $e) {

            if ((int) ($e->errorInfo[1] ?? 0) === 1062) {
                registerResponse(
                    false,
                    'Username atau email sudah terdaftar.',
                    409
                );
            }

            error_log($e->getMessage());

            registerResponse(
                false,
                'Terjadi kesalahan pada server.',
                500
            );
        }
    }

    // Firebase Google Sign-In: public endpoint, before local session validation.
    if ($action === 'firebase_google_login') {
        $idToken = $input['id_token'] ?? null;
        if (!is_string($idToken) || $idToken === '' || strlen($idToken) > 16384) {
            fail('Firebase ID Token wajib diisi.', 400);
        }
        $config = __DIR__ . '/firebase_config.php';
        $autoload = __DIR__ . '/vendor/autoload.php';
        if (!is_file($config) || !is_file($autoload)) {
            fail('Konfigurasi Firebase server belum lengkap.', 503);
        }
        $projectId = require $config;
        if (!is_string($projectId) || $projectId === 'GANTI_PROJECT_ID_FIREBASE' ||
            !preg_match('/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/D', $projectId)) {
            fail('Firebase Project ID belum diatur.', 503);
        }
        require_once $autoload;
        if (!class_exists(\Firebase\JWT\JWT::class) || !class_exists(\Firebase\JWT\Key::class)) {
            fail('Library firebase/php-jwt belum terpasang.', 503);
        }
        // Fetch Google's public signing certificates over verified HTTPS.
        $url = 'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';
        $curl = curl_init($url);
        curl_setopt_array($curl, [CURLOPT_RETURNTRANSFER => true,
            CURLOPT_CONNECTTIMEOUT => 5, CURLOPT_TIMEOUT => 10,
            CURLOPT_SSL_VERIFYPEER => true, CURLOPT_SSL_VERIFYHOST => 2]);
        $raw = curl_exec($curl);
        $status = curl_getinfo($curl, CURLINFO_HTTP_CODE);
        curl_close($curl);
        $certs = is_string($raw) ? json_decode($raw, true) : null;
        if ($status !== 200 || !is_array($certs) || !$certs) {
            fail('Server gagal mengambil sertifikat Firebase.', 503);
        }
        try {
            $keys = [];
            foreach ($certs as $kid => $cert) {
                if (is_string($cert)) $keys[$kid] = new \Firebase\JWT\Key($cert, 'RS256');
            }
            $claims = \Firebase\JWT\JWT::decode($idToken, $keys);
        } catch (\Throwable $e) {
            fail('Firebase ID Token tidak valid atau kedaluwarsa.', 401);
        }
        $now = time();
        $uid = $claims->sub ?? null;
        if (($claims->aud ?? null) !== $projectId ||
            ($claims->iss ?? null) !== 'https://securetoken.google.com/' . $projectId ||
            !is_string($uid) || $uid === '' || strlen($uid) > 128 ||
            !is_int($claims->exp ?? null) || $claims->exp <= $now ||
            !is_int($claims->iat ?? null) || $claims->iat > $now ||
            !is_int($claims->auth_time ?? null) || $claims->auth_time > $now ||
            ($claims->firebase->sign_in_provider ?? null) !== 'google.com' ||
            ($claims->email_verified ?? false) !== true) {
            fail('Identitas Firebase tidak valid atau bukan login Google.', 401);
        }
        // Preserve the stable Google subject already used by the old MySQL schema.
        $googleIds = $claims->firebase->identities->{'google.com'} ?? null;
        $googleId = is_array($googleIds) && count($googleIds) === 1 ? $googleIds[0] : null;
        $email = strtolower(trim((string) ($claims->email ?? '')));
        if (!is_string($googleId) || $googleId === '' || strlen($googleId) > 255 ||
            strlen($email) > 191 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            fail('Identitas atau email Google belum terverifikasi.', 401);
        }
        $payload = ['name' => $claims->name ?? ''];

        // Match stable Google subject, never grant access merely by email.
        $user = query('SELECT id, name, username, role FROM users WHERE google_id = ?', [$googleId])->fetch();
        if (!$user) {
            $existing = query('SELECT id FROM users WHERE email = ? LIMIT 1', [$email])->fetch();
            if ($existing) {
                fail('Email sudah terdaftar. Masuk dengan username dan password akun lama', 409);
            }

            $name = trim((string) ($payload['name'] ?? ''));
            if ($name === '') {
                $name = 'Pengguna Google';
            }
            // Limit to 100 UTF-8 characters without cutting a character in half.
            if (preg_match('/^.{1,100}/us', $name, $match)) {
                $name = $match[0];
            }
            $username = 'google_' . bin2hex(random_bytes(12));
            // Unusable random password for Google-only accounts; never expose it.
            $passwordHash = password_hash(bin2hex(random_bytes(32)), PASSWORD_DEFAULT);
            try {
                query(
                    "INSERT INTO users (name, email, google_id, username, password, role) VALUES (?, ?, ?, ?, ?, 'mahasiswa')",
                    [$name, $email, $googleId, $username, $passwordHash]
                );
            } catch (PDOException $e) {
                if ((int) ($e->errorInfo[1] ?? 0) !== 1062) {
                    throw $e;
                }
                // A concurrent sign-in might have created the same Google account.
                $user = query('SELECT id, name, username, role FROM users WHERE google_id = ?', [$googleId])->fetch();
                if (!$user) {
                    fail('Akun sudah terdaftar atau terjadi konflik. Coba lagi atau gunakan login biasa.', 409);
                }
            }
            if (!$user) {
                $user = query('SELECT id, name, username, role FROM users WHERE google_id = ?', [$googleId])->fetch();
            }
        }
        if (!$user || $user['role'] !== 'mahasiswa') {
            fail('Google Sign-In hanya tersedia untuk akun mahasiswa.', 403);
        }

        // Create exactly the same type of session as normal login.
        $token = bin2hex(random_bytes(32));
        query('UPDATE users SET token_hash = ?, token_expires = DATE_ADD(NOW(), INTERVAL 1 DAY) WHERE id = ?', [hash('sha256', $token), $user['id']]);
        response([
            'id' => (int) $user['id'],
            'name' => $user['name'],
            'username' => $user['username'],
            'role' => $user['role'],
            'token' => $token
        ]);
    }

    // =========================
    // VALIDASI TOKEN LOGIN
    // =========================

    $authorization = $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';

    $token = '';

    // Ambil token dari Authorization Header
    if (preg_match('/^Bearer\s+(\S+)$/i', $authorization, $matches)) {
        $token = $matches[1];
    }

    // Alternatif: ambil token dari JSON body
    if (empty($token)) {
        $token = $input['token'] ?? '';
    }

    // Validasi token
    if (!is_string($token) ||
        !preg_match('/^[a-f0-9]{64}$/i', $token)) {
        fail('Silakan login terlebih dahulu', 401);
    }

    $tokenHash = hash('sha256', $token);

    $user = query(
        'SELECT id, name, username, role
        FROM users
        WHERE token_hash = ?
        AND token_expires > NOW()',
        [$tokenHash]
    )->fetch();

    
    if (!$user) {
        fail('Sesi login tidak valid', 401);
    }

    // =========================
    // MODULE API MULTI-STAND
    // =========================

    require_once __DIR__ . '/modules/catalog.php';
    require_once __DIR__ . '/modules/stands.php';
    require_once __DIR__ . '/modules/products.php';
    require_once __DIR__ . '/modules/orders.php';
    require_once __DIR__ . '/modules/payments.php';
    require_once __DIR__ . '/modules/stand_orders.php';
    require_once __DIR__ . '/modules/finance.php';
    require_once __DIR__ . '/modules/uploads.php';
    require_once __DIR__ . '/modules/customer_profile.php';

    handleCatalog($pdo, $action, $input);
    handleStands($pdo, $action, $input, $user);
    handleProducts($pdo, $action, $input, $user);
    handleOrders($pdo, $action, $input, $user);
    handlePayments($pdo, $action, $input, $user);
    handleStandOrders($pdo, $action, $input, $user);
    handleFinance($pdo, $action, $input, $user);
    handleUploads($pdo, $action, $input, $user);
    handleCustomerProfile($pdo, $action, $input, $user);

    // Nonaktifkan transaksi lama selama migrasi.
    if (in_array($action, [
        'insert_order',
        'update_order',
        'update_payment',
        'update_status',
        'delete_order'
    ], true)) {
        fail('Sistem pemesanan sedang diperbarui.', 503);
    }

    switch ($action) {

        // =========================
        // LOGOUT
        // =========================

        case 'logout':

            query(
                'UPDATE users
                 SET token_hash = NULL,
                     token_expires = NULL
                 WHERE id = ? AND token_hash = ?',
                [$user['id'], $tokenHash]
            );

            response();

        // =========================
        // GET MENU
        // =========================

        
    case 'get_menu':

        $menus = query("
            SELECT
                m.id,
                m.name,
                m.price,
                m.category,
                m.description,
                m.art,
                m.type,
                m.stand_id,
                m.image_url,
                m.stock,
                m.is_available,
                s.name AS stand_name,
                s.stand_number,
                s.is_open

            FROM menu_items m

            INNER JOIN stands s
                ON s.id = m.stand_id

            WHERE m.is_active = 1
            AND m.is_available = 1
            AND s.is_active = 1
            AND s.is_open = 1
            AND (m.stock IS NULL OR m.stock > 0)

            ORDER BY m.id ASC

        ")->fetchAll();

        foreach ($menus as &$menu) {
            $menu['id'] = (int) $menu['id'];
            $menu['price'] = (float) $menu['price'];
            $menu['stand_id'] = (int) $menu['stand_id'];
            $menu['stand_number'] = (int) $menu['stand_number'];
            $menu['is_available'] = (bool) $menu['is_available'];
            $menu['is_open'] = (bool) $menu['is_open'];

            $menu['stock'] = $menu['stock'] === null
                ? null
                : (int) $menu['stock'];
        }

        unset($menu);

        response($menus);


        // =========================
        // GET ORDERS
        // =========================

        case 'get_orders':

            if ($user['role'] === 'admin') {

                $orders = query(
                    'SELECT * FROM orders ORDER BY id DESC'
                )->fetchAll();

            } else {

                $orders = query(
                    'SELECT * FROM orders
                     WHERE user_id = ?
                     ORDER BY id DESC',
                    [$user['id']]
                )->fetchAll();
            }

            foreach ($orders as &$order) {

                $order['id'] = (int) $order['id'];
                $order['total'] = (float) $order['total'];

                $items = query(
                    'SELECT
                        id,
                        order_id,
                        product_name,
                        price,
                        qty,
                        option_label
                    FROM order_items
                    WHERE order_id = ?
                    ORDER BY id ASC',
                    [$order['id']]
                )->fetchAll();

                foreach ($items as &$item) {
                    $item['price'] = (float) $item['price'];
                    $item['qty'] = (int) $item['qty'];
                }

                unset($item);

                $order['items'] = $items;
            }

            unset($order);

            response($orders);

        // =========================
        // CREATE ORDER
        // =========================

        case 'insert_order':

            if ($user['role'] !== 'mahasiswa') {
                fail('Hanya mahasiswa yang dapat memesan', 403);
            }

            $order = $input['order'] ?? [];
            $items = $input['items'] ?? [];

            if (empty($items) || !is_array($items)) {
                fail('Keranjang kosong');
            }

            $customerName = trim($order['customer_name'] ?? '');
            $nim = trim($order['nim'] ?? '');
            $pickupTime = trim($order['pickup_time'] ?? '');

            if (!$customerName || !$nim || !$pickupTime) {
                fail('Data pemesan belum lengkap');
            }

            $paymentMethod = $order['payment_method'] ?? '';

            if (!in_array($paymentMethod, [
                'QRIS',
                'Tunai saat Pengambilan'
            ], true)) {
                fail('Metode pembayaran tidak valid');
            }

            $paymentStatus =
                $paymentMethod === 'QRIS'
                ? 'Sudah Dibayar'
                : 'Belum Dibayar';

            $total = 0;
            $validItems = [];

            foreach ($items as $item) {

                $product = query(
                    'SELECT * FROM menu_items WHERE name = ?',
                    [$item['product_name'] ?? '']
                )->fetch();

                $qty = filter_var(
                    $item['qty'] ?? null,
                    FILTER_VALIDATE_INT
                );

                if (!$product || $qty === false ||
                    $qty < 1 || $qty > 100) {
                    fail('Produk atau jumlah tidak valid');
                }

                $option = $item['option_label'] ?? '';

                $options = $product['type'] === 'drink'
                    ? ['Dingin', 'Hangat']
                    : ['Tidak pedas', 'Sedang', 'Pedas'];

                if (!in_array($option, $options, true)) {
                    fail('Pilihan produk tidak valid');
                }

                $price = (float) $product['price'];

                $total += $price * $qty;

                $validItems[] = [
                    'product_name' => $product['name'],
                    'price' => $price,
                    'qty' => $qty,
                    'option_label' => $option
                ];
            }

            $pdo->beginTransaction();

            query(
                'INSERT INTO orders (
                    user_id,
                    customer_name,
                    nim,
                    pickup_time,
                    payment_method,
                    payment_status,
                    note,
                    total,
                    status,
                    created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                [
                    $user['id'],
                    $customerName,
                    $nim,
                    $pickupTime,
                    $paymentMethod,
                    $paymentStatus,
                    $order['note'] ?? '',
                    $total,
                    'Menunggu diambil',
                    date('Y-m-d\TH:i:s')
                ]
            );

            $id = (int) $pdo->lastInsertId();

            $code = 'KNT-' . str_pad(
                $id,
                4,
                '0',
                STR_PAD_LEFT
            );

            query(
                'UPDATE orders SET code = ? WHERE id = ?',
                [$code, $id]
            );

            foreach ($validItems as $item) {

                query(
                    'INSERT INTO order_items (
                        order_id,
                        product_name,
                        price,
                        qty,
                        option_label
                    ) VALUES (?, ?, ?, ?, ?)',
                    [
                        $id,
                        $item['product_name'],
                        $item['price'],
                        $item['qty'],
                        $item['option_label']
                    ]
                );
            }

            $saved = query(
                'SELECT * FROM orders WHERE id = ?',
                [$id]
            )->fetch();

            $saved['id'] = $id;
            $saved['total'] = (float) $saved['total'];
            $saved['items'] = $validItems;

            $pdo->commit();

            response($saved);

        // =========================
        // UPDATE ORDER
        // =========================

        case 'update_order':

            $order = $input['order'] ?? [];

            $existing = query(
                'SELECT id FROM orders
                 WHERE id = ?
                 AND user_id = ?
                 AND status = ?',
                [
                    $order['id'] ?? 0,
                    $user['id'],
                    'Menunggu diambil'
                ]
            )->fetch();

            if (!$existing) {
                fail('Pesanan tidak dapat diubah', 403);
            }

            $customerName = trim($order['customer_name'] ?? '');
            $nim = trim($order['nim'] ?? '');
            $pickupTime = trim($order['pickup_time'] ?? '');

            if (!$customerName || !$nim || !$pickupTime) {
                fail('Data pemesan belum lengkap');
            }

            $stmt = query(
                'UPDATE orders
                 SET customer_name = ?,
                     nim = ?,
                     pickup_time = ?,
                     note = ?
                 WHERE id = ?
                 AND user_id = ?
                 AND status = ?',
                [
                    $customerName,
                    $nim,
                    $pickupTime,
                    $order['note'] ?? '',
                    $order['id'],
                    $user['id'],
                    'Menunggu diambil'
                ]
            );

            response($stmt->rowCount());

        // =========================
        // KONFIRMASI PEMBAYARAN
        // =========================

        case 'update_payment':

            adminOnly($user);

            $stmt = query(
                'UPDATE orders
                 SET payment_status = ?
                 WHERE id = ?
                 AND payment_method = ?
                 AND payment_status = ?
                 AND status = ?',
                [
                    'Sudah Dibayar',
                    $input['id'] ?? 0,
                    'Tunai saat Pengambilan',
                    'Belum Dibayar',
                    'Menunggu diambil'
                ]
            );

            if ($stmt->rowCount() === 0) {
                fail('Pembayaran tidak dapat dikonfirmasi');
            }

            response($stmt->rowCount());

        // =========================
        // UPDATE STATUS PESANAN
        // =========================

        case 'update_status':

            adminOnly($user);

            $stmt = query(
                'UPDATE orders
                 SET status = ?
                 WHERE id = ?
                 AND payment_status = ?
                 AND status = ?',
                [
                    'Selesai',
                    $input['id'] ?? 0,
                    'Sudah Dibayar',
                    'Menunggu diambil'
                ]
            );

            if ($stmt->rowCount() === 0) {
                fail('Pesanan tidak dapat diselesaikan');
            }

            response($stmt->rowCount());

        // =========================
        // DELETE ORDER
        // =========================

        case 'delete_order':

            $stmt = query(
                'DELETE FROM orders
                 WHERE id = ?
                 AND user_id = ?
                 AND status = ?',
                [
                    $input['id'] ?? 0,
                    $user['id'],
                    'Menunggu diambil'
                ]
            );

            if ($stmt->rowCount() === 0) {
                fail('Pesanan tidak dapat dibatalkan');
            }

            response();

        default:
            fail('Endpoint tidak ditemukan', 404);
    }

} catch (Throwable $e) {

    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }

    error_log($e->getMessage());

    fail('Terjadi kesalahan pada server', 500);
}