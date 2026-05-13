-- ============================================================
--  MẠNG XÃ HỘI THU NHỎ – MySQL Script hoàn chỉnh
--  Bao gồm: Schema, Constraints, Mock Data, Views,
--           Stored Procedures, Triggers (+ Nâng cao)
-- ============================================================

-- ============================================================
-- PHẦN 1: KHỞI TẠO SCHEMA
-- ============================================================

DROP DATABASE IF EXISTS social_network;
CREATE DATABASE social_network CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE social_network;

-- Bảng users
CREATE TABLE users (
    user_id    INT          NOT NULL AUTO_INCREMENT,
    username   VARCHAR(50)  NOT NULL,
    password   VARCHAR(255) NOT NULL,
    email      VARCHAR(100) NOT NULL,
    created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id),
    UNIQUE KEY uq_username (username),
    UNIQUE KEY uq_email    (email)
);

-- Bảng posts (có like_count & comment_count để trigger cập nhật)
CREATE TABLE posts (
    post_id       INT          NOT NULL AUTO_INCREMENT,
    user_id       INT          NOT NULL,
    content       TEXT         NOT NULL,
    like_count    INT          NOT NULL DEFAULT 0,
    comment_count INT          NOT NULL DEFAULT 0,
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (post_id),
    CONSTRAINT fk_posts_user FOREIGN KEY (user_id) REFERENCES users (user_id),
    FULLTEXT KEY ft_posts_content (content)
);

-- Bảng comments
CREATE TABLE comments (
    comment_id INT          NOT NULL AUTO_INCREMENT,
    post_id    INT          NOT NULL,
    user_id    INT          NOT NULL,
    content    TEXT         NOT NULL,
    created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (comment_id),
    CONSTRAINT fk_comments_post FOREIGN KEY (post_id) REFERENCES posts    (post_id),
    CONSTRAINT fk_comments_user FOREIGN KEY (user_id) REFERENCES users    (user_id)
);

-- Bảng likes (UNIQUE để mỗi người chỉ like 1 bài 1 lần)
CREATE TABLE likes (
    like_id    INT      NOT NULL AUTO_INCREMENT,
    user_id    INT      NOT NULL,
    post_id    INT      NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (like_id),
    UNIQUE KEY uq_like_user_post (user_id, post_id),
    CONSTRAINT fk_likes_user FOREIGN KEY (user_id) REFERENCES users (user_id),
    CONSTRAINT fk_likes_post FOREIGN KEY (post_id) REFERENCES posts (post_id)
);

-- Bảng friends
CREATE TABLE friends (
    friend_id  INT      NOT NULL AUTO_INCREMENT,
    user_id    INT      NOT NULL,
    friend_uid INT      NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (friend_id),
    CONSTRAINT fk_friends_user   FOREIGN KEY (user_id)    REFERENCES users (user_id),
    CONSTRAINT fk_friends_friend FOREIGN KEY (friend_uid) REFERENCES users (user_id)
);

-- Bảng post_logs (Nâng cao – Audit Log)
CREATE TABLE post_logs (
    log_id       INT          NOT NULL AUTO_INCREMENT,
    post_id      INT          NOT NULL,
    post_content TEXT         NOT NULL,
    deleted_at   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (log_id)
);


-- ============================================================
-- PHẦN 2: DỮ LIỆU MẪU (MOCK DATA)
-- ============================================================

INSERT INTO users (username, password, email) VALUES
    ('alice',   SHA2('pass_alice',   256), 'alice@example.com'),
    ('bob',     SHA2('pass_bob',     256), 'bob@example.com'),
    ('charlie', SHA2('pass_charlie', 256), 'charlie@example.com');

INSERT INTO posts (user_id, content) VALUES
    (1, 'Xin chào mọi người! Đây là bài viết đầu tiên của Alice.'),
    (2, 'Bob ở đây. Hôm nay thời tiết thật đẹp!'),
    (3, 'Charlie chia sẻ: Học MySQL thật thú vị.');

-- Likes (trigger sẽ tự cập nhật like_count)
INSERT INTO likes (user_id, post_id) VALUES
    (2, 1),   -- Bob like bài Alice
    (3, 1),   -- Charlie like bài Alice
    (1, 2),   -- Alice like bài Bob
    (3, 2),   -- Charlie like bài Bob
    (1, 3);   -- Alice like bài Charlie

-- Comments (trigger sẽ tự cập nhật comment_count)
INSERT INTO comments (post_id, user_id, content) VALUES
    (1, 2, 'Chào Alice! Rất vui được gặp bạn.'),
    (1, 3, 'Bài viết hay lắm Alice ơi!'),
    (2, 1, 'Đúng vậy Bob, thời tiết hôm nay tuyệt cú mèo!'),
    (3, 2, 'Đồng ý Charlie, MySQL cực kỳ thú vị.');

-- Friends
INSERT INTO friends (user_id, friend_uid) VALUES
    (1, 2),   -- Alice → Bob
    (2, 3),   -- Bob   → Charlie
    (1, 3);   -- Alice → Charlie


-- ============================================================
-- PHẦN 3: KHUNG NHÌN (VIEW) – Chức năng 1
-- ============================================================

CREATE OR REPLACE VIEW view_user_info AS
    SELECT user_id,
           username,
           email,
           created_at
    FROM   users;
    -- KHÔNG chứa cột password


-- ============================================================
-- PHẦN 4: STORED PROCEDURES
-- ============================================================

DELIMITER $$

-- ----------------------------------------------------------
-- Chức năng 2: Đăng ký tài khoản
-- ----------------------------------------------------------
CREATE PROCEDURE sp_add_user (
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email    VARCHAR(100)
)
BEGIN
    DECLARE v_exists INT DEFAULT 0;

    SELECT COUNT(*) INTO v_exists
    FROM   users
    WHERE  email    = p_email
        OR username = p_username;

    IF v_exists > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Lỗi: Email hoặc Username đã tồn tại trong hệ thống.';
    ELSE
        INSERT INTO users (username, password, email)
        VALUES (p_username, SHA2(p_password, 256), p_email);

        SELECT LAST_INSERT_ID() AS new_user_id,
               'Đăng ký tài khoản thành công.' AS message;
    END IF;
END$$


-- ----------------------------------------------------------
-- Chức năng 4: Thống kê hoạt động người dùng
-- ----------------------------------------------------------
CREATE PROCEDURE sp_user_activity_report ()
BEGIN
    SELECT
        u.user_id,
        u.username,
        COUNT(DISTINCT p.post_id)    AS total_posts,
        COUNT(DISTINCT l.like_id)    AS total_likes_given,
        COUNT(DISTINCT c.comment_id) AS total_comments
    FROM       users    u
    LEFT JOIN  posts    p ON p.user_id = u.user_id
    LEFT JOIN  likes    l ON l.user_id = u.user_id
    LEFT JOIN  comments c ON c.user_id = u.user_id
    GROUP BY   u.user_id, u.username
    ORDER BY   u.user_id;
END$$


-- ----------------------------------------------------------
-- Chức năng 5: Xóa tài khoản toàn vẹn (Transaction)
-- ----------------------------------------------------------
CREATE PROCEDURE sp_delete_user (
    IN p_user_id INT
)
BEGIN
    DECLARE v_exists INT DEFAULT 0;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Lỗi khi xóa tài khoản – Giao dịch đã được hoàn tác (ROLLBACK).';
    END;

    -- Kiểm tra user tồn tại trước khi mở transaction
    SELECT COUNT(*) INTO v_exists FROM users WHERE user_id = p_user_id;
    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Lỗi: Không tìm thấy tài khoản cần xóa.';
    END IF;

    START TRANSACTION;

        -- Bước 1: Xóa likes của user
        DELETE FROM likes    WHERE user_id = p_user_id;

        -- Bước 2: Xóa likes trên các bài viết của user
        DELETE FROM likes    WHERE post_id IN (SELECT post_id FROM posts WHERE user_id = p_user_id);

        -- Bước 3: Xóa comments của user
        DELETE FROM comments WHERE user_id = p_user_id;

        -- Bước 4: Xóa comments trên các bài viết của user
        DELETE FROM comments WHERE post_id IN (SELECT post_id FROM posts WHERE user_id = p_user_id);

        -- Bước 5: Xóa quan hệ bạn bè (cả 2 chiều)
        DELETE FROM friends  WHERE user_id = p_user_id OR friend_uid = p_user_id;

        -- Bước 6: Xóa bài viết của user (trigger sẽ ghi vào post_logs)
        DELETE FROM posts    WHERE user_id = p_user_id;

        -- Bước 7: Xóa user
        DELETE FROM users    WHERE user_id = p_user_id;

    COMMIT;

    SELECT CONCAT('Tài khoản user_id = ', p_user_id, ' đã được xóa thành công.') AS message;
END$$


DELIMITER ;


-- ============================================================
-- PHẦN 5: TRIGGERS
-- ============================================================

DELIMITER $$

-- ----------------------------------------------------------
-- Chức năng 3a: Tự động +1 like_count khi INSERT likes
-- ----------------------------------------------------------
CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET    like_count = like_count + 1
    WHERE  post_id = NEW.post_id;
END$$


-- ----------------------------------------------------------
-- Chức năng 3b: Tự động -1 like_count khi DELETE likes
--              Chặn giảm xuống dưới 0
-- ----------------------------------------------------------
CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET    like_count = CASE
                            WHEN like_count > 0 THEN like_count - 1
                            ELSE 0
                        END
    WHERE  post_id = OLD.post_id;
END$$


-- ----------------------------------------------------------
-- Chức năng 3c: Tự động +1 comment_count khi INSERT comments
-- ----------------------------------------------------------
CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET    comment_count = comment_count + 1
    WHERE  post_id = NEW.post_id;
END$$


-- ----------------------------------------------------------
-- Chức năng 3d: Tự động -1 comment_count khi DELETE comments
--              Chặn giảm xuống dưới 0
-- ----------------------------------------------------------
CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET    comment_count = CASE
                               WHEN comment_count > 0 THEN comment_count - 1
                               ELSE 0
                           END
    WHERE  post_id = OLD.post_id;
END$$


-- ----------------------------------------------------------
-- Chức năng 6: Kiểm soát kết bạn (BEFORE INSERT)
-- ----------------------------------------------------------
CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN
    -- Lỗi 1: Tự kết bạn với chính mình
    IF NEW.user_id = NEW.friend_uid THEN
        SIGNAL SQLSTATE '45001'
            SET MESSAGE_TEXT = 'Lỗi: Không thể tự kết bạn với chính mình.';
    END IF;

    -- Lỗi 2: Cặp kết bạn đã tồn tại (chiều thuận)
    IF EXISTS (
        SELECT 1 FROM friends
        WHERE  user_id    = NEW.user_id
          AND  friend_uid = NEW.friend_uid
    ) THEN
        SIGNAL SQLSTATE '45002'
            SET MESSAGE_TEXT = 'Lỗi: Cặp kết bạn này đã tồn tại trong hệ thống.';
    END IF;

    -- Lỗi 3: Lời mời đảo chiều (B gửi cho A khi A đã gửi cho B)
    IF EXISTS (
        SELECT 1 FROM friends
        WHERE  user_id    = NEW.friend_uid
          AND  friend_uid = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45003'
            SET MESSAGE_TEXT = 'Lỗi: Đã tồn tại lời mời kết bạn theo chiều ngược lại.';
    END IF;
END$$


-- ----------------------------------------------------------
-- Nâng cao: Audit Log – Ghi lại bài viết trước khi xóa
-- ----------------------------------------------------------
CREATE TRIGGER tg_after_post_delete
AFTER DELETE ON posts
FOR EACH ROW
BEGIN
    INSERT INTO post_logs (post_id, post_content, deleted_at)
    VALUES (OLD.post_id, OLD.content, NOW());
END$$


DELIMITER ;


-- ============================================================
-- PHẦN 6: KIỂM THỬ (TEST SCRIPTS)
-- ============================================================

-- Xem dữ liệu sau khi mock data chạy xong
SELECT 'Kiểm tra like_count và comment_count sau mock data:' AS info;
SELECT post_id, LEFT(content, 40) AS content_preview, like_count, comment_count
FROM   posts;

-- Test View
SELECT 'Test view_user_info (không có cột password):' AS info;
SELECT * FROM view_user_info;

-- Test sp_add_user – tài khoản mới
SELECT 'Test sp_add_user – tài khoản mới:' AS info;
CALL sp_add_user('david', 'pass_david', 'david@example.com');

-- Test sp_add_user – email trùng → lỗi
SELECT 'Test sp_add_user – email trùng (kỳ vọng lỗi):' AS info;
CALL sp_add_user('newuser', 'pass123', 'alice@example.com');

-- Test sp_user_activity_report
SELECT 'Test sp_user_activity_report:' AS info;
CALL sp_user_activity_report();

-- Test tg_before_friend_insert – tự kết bạn → lỗi
SELECT 'Test trigger tự kết bạn (kỳ vọng lỗi):' AS info;
INSERT INTO friends (user_id, friend_uid) VALUES (1, 1);

-- Test tg_before_friend_insert – đảo chiều → lỗi
SELECT 'Test trigger đảo chiều (kỳ vọng lỗi):' AS info;
INSERT INTO friends (user_id, friend_uid) VALUES (2, 1);

-- Test sp_delete_user (xóa charlie – user_id = 3)
SELECT 'Test sp_delete_user (xóa user_id = 3 – charlie):' AS info;
CALL sp_delete_user(3);

-- Kiểm tra post_logs sau khi xóa charlie (bài viết của charlie bị log lại)
SELECT 'Kiểm tra post_logs (Audit Log):' AS info;
SELECT * FROM post_logs;

-- Kiểm tra users còn lại
SELECT 'Danh sách users còn lại:' AS info;
SELECT * FROM view_user_info;