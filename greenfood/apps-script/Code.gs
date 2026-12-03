/**
 * GFOOD – nhận đăng ký báo giá từ greenfood.food và lưu vào Google Sheet.
 *
 * Cài đặt (làm 1 lần, trong chính file Google Sheet cần lưu dữ liệu):
 *   1. Mở Sheet > Tiện ích mở rộng (Extensions) > Apps Script.
 *   2. Xoá nội dung có sẵn, dán toàn bộ file này vào, bấm Lưu.
 *   3. Chọn hàm `setup` ở thanh trên, bấm Chạy (Run) và cấp quyền khi Google hỏi.
 *   4. Triển khai (Deploy) > Tạo bản triển khai mới (New deployment) > loại "Ứng dụng web" (Web app):
 *        - Thực thi với tư cách (Execute as): Tôi (Me)
 *        - Người có quyền truy cập (Who has access): Bất kỳ ai (Anyone)
 *      Bấm Triển khai, chép "URL ứng dụng web" (kết thúc bằng /exec).
 *   5. Khi sửa code sau này: Deploy > Manage deployments > bút chì > Version: New version > Deploy
 *      (giữ nguyên URL, không cần sửa website).
 */

// ===== CẤU HÌNH =====
const SHEET_NAME   = 'Greenfood';         // tên tab lưu dữ liệu (tự tạo nếu chưa có)
const NOTIFY_EMAIL = '';                   // điền email để nhận thông báo mỗi đăng ký mới, để trống nếu không cần
const MAX_FLAVORS  = 4;
const TIMEZONE     = 'Asia/Ho_Chi_Minh';

const HEADERS = [
  'Thời gian', 'Họ và tên', 'Công ty / Doanh nghiệp', 'Chức vụ / Phòng ban',
  'Số điện thoại / Zalo', 'Email công việc',
  'Vị ưu tiên 1', 'Vị ưu tiên 2', 'Vị ưu tiên 3', 'Vị ưu tiên 4', 'Số vị chọn',
  'Trang gửi'
];

/** Nhận dữ liệu từ form trên website. */
function doPost(e) {
  const lock = LockService.getScriptLock();
  try {
    lock.waitLock(20000);
    const p = (e && e.parameter) || {};

    // Bẫy spam: ô ẩn "website" người thật không thấy nên luôn trống.
    if (p.website) return json_({ ok: true });

    const name    = clean_(p.name, 120);
    const company = clean_(p.company, 200);
    const role    = clean_(p.role, 120);
    const phone   = clean_(p.phone, 40);
    const email   = clean_(p.email, 160);
    const flavors = String(p.flavors || '')
      .split('|').map(s => clean_(s, 120)).filter(Boolean).slice(0, MAX_FLAVORS);

    const errors = [];
    if (!name) errors.push('name');
    if (phone.replace(/\D/g, '').length < 9) errors.push('phone');
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) errors.push('email');
    if (flavors.length < 1) errors.push('flavors');
    if (errors.length) return json_({ ok: false, errors: errors });

    const sheet = getSheet_();
    const now = Utilities.formatDate(new Date(), TIMEZONE, 'dd/MM/yyyy HH:mm:ss');
    const fl = flavors.concat(['', '', '', '']).slice(0, MAX_FLAVORS);
    sheet.appendRow([
      now, safe_(name), safe_(company), safe_(role),
      "'" + phone,                // giữ số 0 đầu
      safe_(email),
      fl[0], fl[1], fl[2], fl[3], flavors.length,
      safe_(clean_(p.page, 300))
    ]);

    if (NOTIFY_EMAIL) {
      MailApp.sendEmail({
        to: NOTIFY_EMAIL,
        subject: 'GFOOD – Đăng ký báo giá mới: ' + (company || name),
        body: [
          'Họ tên: ' + name, 'Công ty: ' + company, 'Chức vụ: ' + role,
          'SĐT/Zalo: ' + phone, 'Email: ' + email,
          'Vị ưu tiên: ' + flavors.join(', '),
          '', 'Xem tất cả: ' + SpreadsheetApp.getActive().getUrl()
        ].join('\n')
      });
    }
    return json_({ ok: true });
  } catch (err) {
    console.error(err);
    return json_({ ok: false, errors: ['server'] });
  } finally {
    lock.releaseLock();
  }
}

/** Mở URL /exec trên trình duyệt để kiểm tra script đang chạy. */
function doGet() {
  return json_({ ok: true, service: 'gfood-quote', sheet: SHEET_NAME });
}

/** Chạy 1 lần để tạo tab + tiêu đề và cấp quyền. */
function setup() {
  getSheet_();
}

// ===== HÀM PHỤ =====
function getSheet_() {
  const ss = SpreadsheetApp.getActive();
  let sh = ss.getSheetByName(SHEET_NAME);
  if (!sh) sh = ss.insertSheet(SHEET_NAME);
  if (sh.getLastRow() === 0) {
    sh.getRange(1, 1, 1, HEADERS.length).setValues([HEADERS])
      .setFontWeight('bold').setBackground('#0a7a1c').setFontColor('#ffffff');
    sh.setFrozenRows(1);
    sh.setColumnWidths(1, HEADERS.length, 170);
  }
  return sh;
}

function clean_(v, max) {
  return String(v == null ? '' : v).replace(/[\r\n\t]+/g, ' ').trim().slice(0, max);
}

// Chặn chèn công thức (=, +, -, @) vào ô tính.
function safe_(v) {
  return /^[=+\-@]/.test(v) ? "'" + v : v;
}

function json_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
