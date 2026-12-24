# Mở dạng sóng bằng GTKWave giống ảnh trong báo cáo

Chạy trong thư mục `sim/` của dự án:

    make wave N=4
    gtkwave -S ../docs/screenshots_src/zoom.tcl wave.vcd ../docs/screenshots_src/wave.gtkw

- `wave.gtkw`: danh sách tín hiệu, tên hiển thị, định dạng số (hex, số có dấu)
- `state_filter.txt`: đổi giá trị trạng thái FSM 0..4 thành IDLE, CLEAR, FEED, DRAIN, DONE
- `zoom.tcl`: phóng to đúng khoảng 360–525 ns (phép nhân đầu tiên) và đặt vạch tại 495 ns
