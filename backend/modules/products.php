
<?php

// =====================================
// VALIDASI HARGA PRODUK
// =====================================

function validateProductPrice($value, bool $nullable = false)
{
    if ($nullable && ($value === null || $value === '')) {
        return null;
    }

    if (
        !is_numeric($value) ||
        !preg_match('/^\d{1,10}(\.0{1,2})?$/D', (string) $value) ||
        (!$nullable && (float) $value <= 0)
    ) {
        fail('Harga produk tidak valid.', 400);
    }

    return (int) $value;
}


// =====================================
// VALIDASI DATA PRODUK
// =====================================

function validateProductData(array $input): array
{
    $data = [];

    foreach (['name', 'category', 'description'] as $field) {

        if (!array_key_exists($field, $input)) {
            continue;
        }

        if (!is_string($input[$field])) {
            fail('Data produk tidak valid.', 400);
        }

        $data[$field] = trim($input[$field]);
    }

    if (isset($data['name']) &&
        ($data['name'] === '' || strlen($data['name']) > 100)) {
        fail('Nama produk tidak valid.', 400);
    }

    if (isset($data['category']) &&
        ($data['category'] === '' || strlen($data['category']) > 50)) {
        fail('Kategori produk tidak valid.', 400);
    }

    if (isset($data['description']) &&
        strlen($data['description']) > 5000) {
        fail('Deskripsi terlalu panjang.', 400);
    }

    if (array_key_exists('price', $input)) {
        $data['price'] = validateProductPrice($input['price']);
    }

    if (array_key_exists('cost_price', $input)) {
        $data['cost_price'] = validateProductPrice(
            $input['cost_price'], true
        );
    }

    if (array_key_exists('type', $input)) {

        if (!in_array($input['type'], ['food', 'drink'], true)) {
            fail('Tipe produk tidak valid.', 400);
        }

        $data['type'] = $input['type'];

        $data['art'] = $input['type'] === 'drink'
            ? 'tea'
            : 'plate';
    }

    if (array_key_exists('stock', $input)) {

        if ($input['stock'] === null || $input['stock'] === '') {
            $data['stock'] = null;
        } else {

            $stock = filter_var(
                $input['stock'],
                FILTER_VALIDATE_INT,
                [
                    'options' => [
                        'min_range' => 0,
                        'max_range' => 1000000
                    ]
                ]
            );

            if ($stock === false) {
                fail('Jumlah stok tidak valid.', 400);
            }

            $data['stock'] = $stock;
        }
    }

    if (array_key_exists('image_url', $input)) {

        $url = $input['image_url'];

        if ($url === null || $url === '') {
            $data['image_url'] = null;
        } else {

            if (
                !is_string($url) ||
                strlen($url) > 500 ||
                !filter_var($url, FILTER_VALIDATE_URL) ||
                !in_array(
                    parse_url($url, PHP_URL_SCHEME),
                    ['http', 'https'],
                    true
                )
            ) {
                fail('URL gambar tidak valid.', 400);
            }

            $data['image_url'] = $url;
        }
    }

    foreach (['is_available', 'is_active'] as $field) {

        if (!array_key_exists($field, $input)) {
            continue;
        }

        $value = filter_var(
            $input[$field],
            FILTER_VALIDATE_BOOLEAN,
            FILTER_NULL_ON_FAILURE
        );

        if ($value === null || $input[$field] === null) {
            fail('Status produk tidak valid.', 400);
        }

        $data[$field] = (int) $value;
    }

    return $data;
}


// =====================================
// FORMAT DATA PRODUK
// =====================================

function formatStandProduct(array $product): array
{
    $product['id'] = (int) $product['id'];
    $product['stand_id'] = (int) $product['stand_id'];
    $product['price'] = (float) $product['price'];

    $product['cost_price'] = $product['cost_price'] === null
        ? null
        : (float) $product['cost_price'];

    $product['stock'] = $product['stock'] === null
        ? null
        : (int) $product['stock'];

    $product['is_available'] = (bool) $product['is_available'];
    $product['is_active'] = (bool) $product['is_active'];

    return $product;
}


// =====================================
// CEK KEPEMILIKAN PRODUK
// =====================================

function getOwnedProduct(
    PDO $pdo,
    int $productId,
    int $standId
): array {

    $stmt = $pdo->prepare("
        SELECT *
        FROM menu_items
        WHERE id = ?
        AND stand_id = ?
        LIMIT 1
    ");

    $stmt->execute([$productId, $standId]);

    $product = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$product) {
        fail('Produk tidak ditemukan.', 404);
    }

    return formatStandProduct($product);
}


// =====================================
// HANDLE API PRODUK STAND
// =====================================

function handleProducts(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    $actions = [
        'stand_get_products',
        'stand_create_product',
        'stand_update_product',
        'stand_delete_product',
        'stand_update_availability'
    ];

    if (!in_array($action, $actions, true)) {
        return;
    }

    $stand = getOwnedStand($pdo, $user);

    $standId = (int) $stand['id'];


    // =====================================
    // GET ALL OWN PRODUCTS
    // =====================================

    if ($action === 'stand_get_products') {

        $stmt = $pdo->prepare("
            SELECT *
            FROM menu_items
            WHERE stand_id = ?
            ORDER BY is_active DESC, id DESC
        ");

        $stmt->execute([$standId]);

        $products = array_map(
            'formatStandProduct',
            $stmt->fetchAll(PDO::FETCH_ASSOC)
        );

        response($products);
    }


    // =====================================
    // CREATE PRODUCT
    // =====================================

    if ($action === 'stand_create_product') {

        $data = validateProductData($input);

        foreach (['name', 'price', 'category', 'type'] as $field) {
            if (!isset($data[$field])) {
                fail('Data produk belum lengkap.', 400);
            }
        }

        try {

            $stmt = $pdo->prepare("
                INSERT INTO menu_items (
                    stand_id,
                    name,
                    price,
                    category,
                    description,
                    art,
                    type,
                    image_url,
                    cost_price,
                    stock,
                    is_available,
                    is_active
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ");

            $stmt->execute([
                $standId,
                $data['name'],
                $data['price'],
                $data['category'],
                $data['description'] ?? '',
                $data['art'],
                $data['type'],
                $data['image_url'] ?? null,
                $data['cost_price'] ?? null,
                $data['stock'] ?? null,
                $data['is_available'] ?? 1,
                $data['is_active'] ?? 1
            ]);

        } catch (PDOException $e) {

            if ((int) ($e->errorInfo[1] ?? 0) === 1062) {
                fail('Nama produk sudah digunakan di stand ini.', 409);
            }

            throw $e;
        }

        $productId = (int) $pdo->lastInsertId();

        response(
            getOwnedProduct($pdo, $productId, $standId)
        );
    }


    // =====================================
    // VALIDASI PRODUCT ID
    // =====================================

    $productId = filter_var(
        $input['product_id'] ?? null,
        FILTER_VALIDATE_INT
    );

    if (!$productId || $productId < 1) {
        fail('ID produk tidak valid.', 400);
    }

    getOwnedProduct($pdo, $productId, $standId);


    // =====================================
    // UPDATE PRODUCT
    // =====================================

    if ($action === 'stand_update_product') {

        $data = validateProductData($input);

        if (empty($data)) {
            fail('Tidak ada data yang diperbarui.', 400);
        }

        $fields = [];
        $values = [];

        // Nama kolom hanya berasal dari validator.

        foreach ($data as $key => $value) {
            $fields[] = "`$key` = ?";
            $values[] = $value;
        }

        $values[] = $productId;
        $values[] = $standId;

        try {

            $stmt = $pdo->prepare("
                UPDATE menu_items
                SET " . implode(', ', $fields) . "
                WHERE id = ?
                AND stand_id = ?
            ");

            $stmt->execute($values);

        } catch (PDOException $e) {

            if ((int) ($e->errorInfo[1] ?? 0) === 1062) {
                fail('Nama produk sudah digunakan di stand ini.', 409);
            }

            throw $e;
        }

        response(
            getOwnedProduct($pdo, $productId, $standId)
        );
    }


    // =====================================
    // UPDATE PRODUCT AVAILABILITY
    // =====================================

    if ($action === 'stand_update_availability') {

        if (!array_key_exists('is_available', $input)) {
            fail('Status ketersediaan wajib diisi.', 400);
        }

        $data = validateProductData([
            'is_available' => $input['is_available']
        ]);

        $stmt = $pdo->prepare("
            UPDATE menu_items
            SET is_available = ?
            WHERE id = ?
            AND stand_id = ?
        ");

        $stmt->execute([
            $data['is_available'],
            $productId,
            $standId
        ]);

        response(
            getOwnedProduct($pdo, $productId, $standId)
        );
    }


    // =====================================
    // SOFT DELETE PRODUCT
    // =====================================

    if ($action === 'stand_delete_product') {

        $stmt = $pdo->prepare("
            UPDATE menu_items
            SET is_active = 0
            WHERE id = ?
            AND stand_id = ?
        ");

        $stmt->execute([
            $productId,
            $standId
        ]);

        response([
            'message' => 'Produk berhasil dinonaktifkan.'
        ]);
    }
}
