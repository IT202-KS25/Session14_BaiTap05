-- Trình bày phương án trao đổi dữ liệu: Procedure Master sẽ dùng loại tham số nào (IN/OUT/INOUT) để "hứng" kết quả mã giường từ Procedure phụ trả về?

-- Trả lời: Dùng tham số OUT vì procedure phụ cần trả ngược kết quả mã giường về cho procedure Master

DELIMITER //

CREATE PROCEDURE FindAvailableBed(
    IN p_department_id INT,
    OUT p_bed_id INT
)
BEGIN
    SELECT bed_id INTO p_bed_id
    FROM Beds
    WHERE dept_id = p_department_id AND patient_id IS NULL
    LIMIT 1;
END //
DELIMITER ;

DELIMITER //

CREATE PROCEDURE AdmitPatient(
    IN p_patient_id INT,
    IN p_doctor_id INT,
    IN p_appointment_time DATETIME,
    IN p_department_id INT,
    OUT p_message VARCHAR(255)
)
BEGIN
    DECLARE v_bed_id INT;
    DECLARE v_patient_exists INT;
    DECLARE v_department_exists INT;
    DECLARE v_new_appointment_id INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'System error - Transaction rolled back';
    END;

    START TRANSACTION;
    -- Kiểm tra khoa tồn tại
    SELECT COUNT(*) INTO v_department_exists
    FROM Departments
    WHERE dept_id = p_department_id;

    IF v_department_exists = 0 THEN
        ROLLBACK;
        SET p_message = 'Reject: Department does not exist';

    ELSE
        -- Kiểm tra bệnh nhân đang nội trú
        SELECT COUNT(*) INTO v_patient_exists
        FROM Beds
        WHERE patient_id = p_patient_id;

        IF v_patient_exists > 0 THEN
            ROLLBACK;
            SET p_message = 'Reject: Patient already admitted';

        ELSE
            -- Gọi procedure tìm giường
            CALL FindAvailableBed(p_department_id, v_bed_id);
            -- Kiểm tra còn giường không
            IF v_bed_id IS NULL THEN
                ROLLBACK;

                SET p_message = 'Reject: Department has no empty bed';

            ELSE
                -- Tạo appointment_id mới
                SELECT IFNULL(MAX(appointment_id), 100) + 1 INTO v_new_appointment_id
                FROM Appointments;

                -- Tạo lịch khám
                INSERT INTO Appointments(appointment_id, patient_id, doctor_id, appointment_date, status)
                VALUES
                (v_new_appointment_id, p_patient_id, p_doctor_id, p_appointment_time,'Pending');

                -- Gán giường
                UPDATE Beds
                SET patient_id = p_patient_id
                WHERE bed_id = v_bed_id;
                
                COMMIT;
                SET p_message = 'Admission successful';

            END IF;
        END IF;
    END IF;
END //

DELIMITER ;

-- Kiểm thử
-- 1. Nhập viện thành công
-- Bệnh nhân 3 chưa có giường.
-- Khoa 2 còn giường 201 trống.
CALL AdmitPatient(3, 101,'2026-06-20 08:00:00', 2, @msg);
SELECT @msg;

-- 2. Bẫy hết giường trống
-- Khoa ICU (dept_id = 3) hiện không còn giường trống.
CALL AdmitPatient( 3, 101,'2026-06-20 09:00:00',3,@msg);
SELECT @msg;
-- Kết quả:Reject: Department has no empty bed


-- 3. Bẫy bệnh nhân đang nội trú
-- Bệnh nhân 1 đang nằm giường 101.
CALL AdmitPatient(1,101,'2026-06-20 10:00:00',2,@msg);
SELECT @msg;
-- Kết quả:Reject: Patient already admitted

-- 4. Chuyển vào khoa không tồn tại
CALL AdmitPatient(3,101,'2026-06-20 11:00:00',999,@msg);
SELECT @msg;
-- Kết quả:Reject: Department does not exist