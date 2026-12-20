import http from 'k6/http';
import { check, sleep } from 'k6';

// เปลี่ยน URL เป็น External IP ของจริงเมื่อคน A + B deploy เสร็จ
const BASE_URL = __ENV.BASE_URL || 'http://<EXTERNAL_IP>';

export const options = {
  stages: [
    { duration: '30s', target: 20 },  // ไต่ขึ้นเป็น 20 users พร้อมกัน
    { duration: '1m', target: 50 },   // ยิงค้างที่ 50 users เพื่อกระตุ้น HPA
    { duration: '30s', target: 0 },   // ค่อยๆ ลดลง
  ],
  thresholds: {
    http_req_duration: ['p(95)<2000'], // 95% ของ request ควรตอบกลับไวกว่า 2 วินาที
    http_req_failed: ['rate<0.05'],    // error น้อยกว่า 5%
  },
};

export default function () {
  // 1. เข้าหน้าแรก
  let resHome = http.get(`${BASE_URL}/`);
  check(resHome, { 'home status 200': (r) => r.status === 200 });
  sleep(1);

  // 2. เข้าดูหน้าสินค้า (product id มาตรฐานของ Online Boutique)
  let resProd = http.get(`${BASE_URL}/product/OLJCESPC7Z`);
  check(resProd, { 'product status 200': (r) => r.status === 200 });
  sleep(1);

  // 3. ดูตะกร้าสินค้า
  let resCart = http.get(`${BASE_URL}/cart`);
  check(resCart, { 'cart status 200': (r) => r.status === 200 });
  sleep(1);
}