

delimiter //

-- trigger 1: kiểm tra khi thêm lịch mới (insert)
create trigger trg_check_double_booking_insert
before insert on appointments
for each row
begin
    -- khai báo biến để đếm số ca trùng
    declare v_conflict_count int;

    -- tìm xem bác sĩ này đã có lịch nào trùng giờ mà chưa bị hủy không
    select count(*) into v_conflict_count
    from appointments
    where doctor_id = new.doctor_id 
      and appointment_date = new.appointment_date
      and status <> 'cancelled';

    -- nếu tìm thấy ít nhất 1 ca trùng, thực hiện chặn
    if v_conflict_count > 0 then
        signal sqlstate '45000'
        set message_text = 'lỗi: bác sĩ đã có lịch hẹn vào khung giờ này';
    end if;
end //


-- trigger 2: kiểm tra khi dời lịch hoặc cập nhật lịch (update)
create trigger trg_check_double_booking_update
before update on appointments
for each row
begin
    declare v_conflict_count int;

    -- logic tương tự insert nhưng thêm điều kiện loại trừ chính nó (ngoại lệ 2)
    select count(*) into v_conflict_count
    from appointments
    where doctor_id = new.doctor_id 
      and appointment_date = new.appointment_date
      and status <> 'cancelled'
      and appointment_id <> old.appointment_id;

    if v_conflict_count > 0 then
        signal sqlstate '45000'
        set message_text = 'lỗi: bác sĩ đã có lịch hẹn vào khung giờ này';
    end if;
end //

delimiter ;


-- 3. kiểm thử nghiệm thu (acceptance testing)

/* kịch bản 1: lịch mới đưa vào khung giờ hoàn toàn trống
   kết quả: thành công.
*/
insert into appointments (doctor_id, appointment_date, status) 
values (10, '2026-06-01 08:00:00', 'pending');

/* kịch bản 2: lịch mới đưa vào khung giờ đang có ca 'pending'
   kết quả: bị chặn & báo lỗi "bác sĩ đã có lịch hẹn...".
*/
insert into appointments (doctor_id, appointment_date, status) 
values (10, '2026-06-01 08:00:00', 'pending');

/* kịch bản 3: lịch mới đưa vào khung giờ đang có ca 'cancelled'
   giả sử ca cũ lúc 09:00 đã bị hủy.
   kết quả: thành công.
*/
-- (giả định có một ca id 500 của bác sĩ 10 lúc 09:00 đang status = 'cancelled')
insert into appointments (doctor_id, appointment_date, status) 
values (10, '2026-06-01 09:00:00', 'pending');

/* kịch bản 4: cập nhật trạng thái từ 'pending' sang 'completed' cho chính nó
   kết quả: thành công (vượt qua ngoại lệ 2, không tự chặn chính mình).
*/
update appointments 
set status = 'completed' 
where doctor_id = 10 and appointment_date = '2026-06-01 08:00:00';