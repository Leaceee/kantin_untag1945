
<?php

function getOwnedStand(PDO $pdo, array $user): array
{
    if ($user['role'] !== 'stand') {
        fail('Akses khusus pihak stand.', 403);
    }

    $stmt = $pdo->prepare("
        SELECT s.*
        FROM stands s
        INNER JOIN stand_users su
            ON su.stand_id = s.id
        WHERE su.user_id = ?
        AND s.is_active = 1
        LIMIT 1
    ");

    $stmt->execute([$user['id']]);

    $stand = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$stand) {
        fail('Stand tidak ditemukan atau tidak aktif.', 403);
    }

    return $stand;
}


function handleStands(
    PDO $pdo,
    string $action,
    array $input,
    array $user
): void {

    switch ($action) {

        // =====================================
        // ADMIN - GET ALL STANDS
        // =====================================

        case 'admin_get_stands':

            adminOnly($user);

            $stmt = $pdo->query("
                SELECT
                    s.*,

                    (
                        SELECT COUNT(*)
                        FROM stand_users su
                        WHERE su.stand_id = s.id
                    ) AS total_accounts,

                    (
                        SELECT COUNT(*)
                        FROM menu_items m
                        WHERE m.stand_id = s.id
                        AND m.is_active = 1
                    ) AS total_products

                FROM stands s
                ORDER BY s.stand_number ASC
            ");

            response($stmt->fetchAll(PDO::FETCH_ASSOC));
            return;


        // =====================================
        // ADMIN - CREATE STAND
        // =====================================

        case 'admin_create_stand':

            adminOnly($user);

            $number = filter_var(
                $input['stand_number'] ?? null,
                FILTER_VALIDATE_INT,
                [
                    'options' => [
                        'min_range' => 1,
                        'max_range' => 9999
                    ]
                ]
            );

            $name = trim((string) ($input['name'] ?? ''));

            $description = trim(
                (string) ($input['description'] ?? '')
            );

            if (
                $number === false ||
                $name === '' ||
                strlen($name) > 100 ||
                strlen($description) > 2000
            ) {
                fail('Data stand tidak valid.', 400);
            }

            try {

                $stmt = $pdo->prepare("
                    INSERT INTO stands (
                        stand_number,
                        name,
                        description,
                        is_open,
                        is_active
                    ) VALUES (?, ?, ?, 0, 1)
                ");

                $stmt->execute([
                    $number,
                    $name,
                    $description
                ]);

            } catch (PDOException $e) {

                if ((int) ($e->errorInfo[1] ?? 0) === 1062) {
                    fail('Nomor stand sudah terdaftar.', 409);
                }

                throw $e;
            }

            response([
                'id' => (int) $pdo->lastInsertId(),
                'message' => 'Stand berhasil ditambahkan.'
            ]);

            return;


        // =====================================
        // ADMIN - CREATE STAND ACCOUNT
        // =====================================

        case 'admin_create_stand_account':

            adminOnly($user);

            $standId = filter_var(
                $input['stand_id'] ?? null,
                FILTER_VALIDATE_INT
            );

            $name = trim((string) ($input['name'] ?? ''));

            $username = trim(
                (string) ($input['username'] ?? '')
            );

            $password = $input['password'] ?? '';

            if (
                !$standId ||
                $standId < 1 ||
                $name === '' ||
                strlen($name) > 100 ||
                !preg_match('/^[a-zA-Z0-9_]{4,50}$/D', $username) ||
                !is_string($password) ||
                strlen($password) < 8 ||
                strlen($password) > 72 ||
                strpos($password, "\0") !== false
            ) {
                fail('Data akun stand tidak valid.', 400);
            }

            $passwordHash = password_hash(
                $password,
                PASSWORD_DEFAULT
            );

            $pdo->beginTransaction();

            try {

                // Pastikan stand tersedia.

                $stmt = $pdo->prepare("
                    SELECT id
                    FROM stands
                    WHERE id = ?
                    AND is_active = 1
                    FOR UPDATE
                ");

                $stmt->execute([$standId]);

                if (!$stmt->fetch()) {
                    $pdo->rollBack();
                    fail('Stand tidak ditemukan.', 404);
                }

                // Buat akun dengan role stand.

                $stmt = $pdo->prepare("
                    INSERT INTO users (
                        name,
                        username,
                        password,
                        role
                    ) VALUES (?, ?, ?, 'stand')
                ");

                $stmt->execute([
                    $name,
                    $username,
                    $passwordHash
                ]);

                $userId = (int) $pdo->lastInsertId();

                // Hubungkan akun dengan stand.

                $stmt = $pdo->prepare("
                    INSERT INTO stand_users (
                        user_id,
                        stand_id
                    ) VALUES (?, ?)
                ");

                $stmt->execute([
                    $userId,
                    $standId
                ]);

                $pdo->commit();

            } catch (Throwable $e) {

                if ($pdo->inTransaction()) {
                    $pdo->rollBack();
                }

                if (
                    $e instanceof PDOException &&
                    (int) ($e->errorInfo[1] ?? 0) === 1062
                ) {
                    fail('Username sudah digunakan.', 409);
                }

                throw $e;
            }

            response([
                'id' => $userId,
                'stand_id' => (int) $standId,
                'username' => $username,
                'role' => 'stand',
                'message' => 'Akun stand berhasil dibuat.'
            ]);

            return;


        // =====================================
        // STAND - GET OWN PROFILE
        // =====================================

        case 'stand_get_profile':

            $stand = getOwnedStand($pdo, $user);

            response($stand);
            return;


        // =====================================
        // STAND - UPDATE OWN PROFILE
        // =====================================

        case 'stand_update_profile':

            $stand = getOwnedStand($pdo, $user);

            $name = trim(
                (string) ($input['name'] ?? $stand['name'])
            );

            $description = trim(
                (string) (
                    $input['description']
                    ?? $stand['description']
                    ?? ''
                )
            );

            $isOpen = filter_var(
                $input['is_open'] ?? $stand['is_open'],
                FILTER_VALIDATE_BOOLEAN,
                FILTER_NULL_ON_FAILURE
            );

            if (
                $name === '' ||
                strlen($name) > 100 ||
                strlen($description) > 2000 ||
                $isOpen === null
            ) {
                fail('Data profil tidak valid.', 400);
            }

            $stmt = $pdo->prepare("
                UPDATE stands
                SET
                    name = ?,
                    description = ?,
                    is_open = ?
                WHERE id = ?
                AND is_active = 1
            ");

            $stmt->execute([
                $name,
                $description,
                (int) $isOpen,
                $stand['id']
            ]);

            response(
                getOwnedStand($pdo, $user)
            );

            return;
    }
}
