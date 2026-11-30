"""Thai translation layer. Maps the English strings in deck_data.build() to Thai.
Layout, art, animation and transitions are untouched, so the Thai deck matches
the English one slide for slide. Tier and tab names come from the app's own
Thai strings (lib/l10n, lib/main.dart). All other Thai is a translation draft
for the owner to review. Alt text stays English."""
from deck_data import _runs, build, check_deck

TH = {
    'A Thai-first flood warning app that works offline and never says ‘Safe’ when it does not know.': 'แอปเตือนน้ำท่วมเพื่อคนไทย ใช้ออฟไลน์ได้ และไม่บอกว่า ‘ปลอดภัย’ ทั้งที่ยังไม่รู้จริง',
    'Flutter app · Python backend · ESP32 sensors': 'แอป Flutter · แบ็กเอนด์ Python · เซนเซอร์ ESP32',
    '2026-11-23': '23 พ.ย. 2026',
    'The problem': 'ปัญหาที่เจอ',
    'Warnings arrive late, often on screens nobody is watching': 'ประกาศเตือนมาช้า แถมไปโผล่บนหน้าจอที่ไม่มีใครดู',
    'People in a flood are scared, one-handed, low battery, weak or no signal': 'ตอนน้ำท่วมคนกำลังตกใจ ถือมือถือมือเดียว แบตใกล้หมด สัญญาณอ่อนหรือไม่มีเลย',
    'Goal: tell a person about a warning for **their location** faster than they would otherwise hear it': 'เป้าหมาย: แจ้งเตือนภัยใน**จุดที่เขาอยู่**ให้เร็วกว่าที่จะรู้จากทางอื่น',
    'What the app does': 'แอปทำอะไรได้บ้าง',
    'Home': 'หน้าแรก',
    'Map': 'แผนที่',
    'Call': 'โทร',
    'Report': 'รายงาน',
    'Guide': 'คู่มือ',
    'Alert band for your area, place in words, hold-to-SOS, nearest shelter, area-tagged notices': 'แถบระดับเตือนภัยของพื้นที่คุณ ชื่อสถานที่ ปุ่ม SOS แบบกดค้าง ศูนย์พักพิงใกล้สุด และประกาศเฉพาะพื้นที่',
    'Offline Bangkok map, about 110 shelters, community-sensor markers': 'แผนที่กรุงเทพฯ แบบออฟไลน์ ศูนย์พักพิงราว 110 แห่ง และจุดเซนเซอร์ชุมชน',
    'One-tap emergency lines; you always press the final call or send': 'แตะเรียกเบอร์ฉุกเฉินได้ทันที แต่ผู้ใช้เป็นคนกดโทรหรือกดส่งเองทุกครั้ง',
    'Photo, location, note; saved on the phone only, and says so first': 'ถ่ายรูป ปักพิกัด และจดโน้ต เก็บไว้ในเครื่องเท่านั้น (แจ้งให้รู้ก่อนบันทึก)',
    'Offline first-aid and evacuation topics, in wording we have approved': 'วิธีปฐมพยาบาลและอพยพ อ่านได้ตอนออฟไลน์ ใช้เฉพาะข้อความที่อนุมัติแล้ว',
    'Every state is icon + word + colour': 'ทุกสถานะบอกครบทั้ง ไอคอน + ข้อความ + สี',
    'Safe': 'ปลอดภัย',
    'Watch': 'เฝ้าระวัง',
    'Warning': 'เตือนภัย',
    'Danger': 'อันตราย',
    'Never colour alone': 'ไม่ใช้สีบอกสถานะอย่างเดียว',
    'Tap targets at least 48 dp, text at least 16 sp': 'ปุ่มแตะใหญ่ไม่ต่ำกว่า 48 dp ตัวหนังสือไม่เล็กกว่า 16 sp',
    'Offline is a normal state, never red': 'ออฟไลน์คือสถานะปกติ ไม่ขึ้นสีแดง',
    'Stale, offline, faulty or missing data is **“no data”**, never Safe': 'ข้อมูลเก่า ออฟไลน์ ผิดพลาด หรือขาดหาย = **“ไม่มีข้อมูล”** ไม่ใช่ปลอดภัย',
    'How it works': 'ระบบทำงานอย่างไร',
    'Phone app': 'แอปบนมือถือ',
    'Caches every snapshot and shows how old it is': 'เก็บสแนปช็อตทุกชุดไว้ในเครื่อง และบอกว่าเก่าแค่ไหน',
    'ESP32 sensors': 'เซนเซอร์ ESP32',
    'signed POST': 'POST ลงนาม',
    'Python backend': 'แบ็กเอนด์ Python',
    'HTTPS JSON': 'HTTPS JSON',
    'TMD official CAP feed': 'ฟีด CAP ทางการของกรมอุตุฯ',
    'Poller': 'ตัวดึงข้อมูล (Poller)',
    'alerts snapshot': 'สแนปช็อตประกาศ',
    'Backend: Python standard library only, SQLite, one process': 'แบ็กเอนด์: ไลบรารีมาตรฐาน Python อย่างเดียว, SQLite, รันโปรเซสเดียว',
    'The phone caches every snapshot and shows how old it is': 'แอปเก็บสแนปช็อตทุกชุดไว้ในเครื่อง และบอกว่าเก่าแค่ไหน',
    'If the poller dies, the snapshot’s own timestamp ages and the app says **“may be out of date”**': 'ถ้าตัวดึงข้อมูลล่ม เวลาบนสแนปช็อตจะเก่าลงเรื่อย ๆ แล้วแอปจะบอกว่า **“ข้อมูลอาจไม่อัปเดต”**',
    'Rules that never bend': 'กฎเหล็กที่ไม่มีข้อยกเว้น',
    'Never a false Safe': 'ไม่ขึ้น ‘ปลอดภัย’ ทั้งที่ไม่รู้',
    'Only an official alert can raise a level': 'ต้องมีประกาศทางการเท่านั้น ถึงจะยกระดับเตือนภัยได้',
    'Observations, not orders': 'รายงานสิ่งที่วัดได้ ไม่ใช่คนออกคำสั่ง',
    'Sensors say “community sensor, not an official gauge”. No official warnings or evacuation orders.': 'เซนเซอร์ติดป้ายว่า “เซนเซอร์ชุมชน ไม่ใช่เครื่องวัดทางการ” ไม่ออกคำเตือนทางการและไม่สั่งอพยพ',
    'Approved words only': 'ใช้เฉพาะข้อความที่อนุมัติแล้ว',
    'Safety text is never reworded; new text is marked DRAFT until approved': 'ไม่แก้ข้อความด้านความปลอดภัยเอง ข้อความใหม่ติดป้าย DRAFT จนกว่าจะอนุมัติ',
    'Privacy': 'ความเป็นส่วนตัว',
    'Keys stay on the server; GPS stays on the phone unless approved': 'คีย์อยู่บนเซิร์ฟเวอร์ พิกัด GPS อยู่ในมือถือ ยกเว้นได้รับอนุมัติ',
    'Where we are': 'ความคืบหน้าตอนนี้',
    'Done and tested': 'เสร็จและเทสต์แล้ว',
    'Not done': 'ยังไม่ได้ทำ',
    'App with 5 tabs, 4 tiers, SOS, offline map': 'แอปครบ 5 แท็บ 4 ระดับเตือนภัย SOS และแผนที่ออฟไลน์',
    'Sensor backend, signed readings': 'แบ็กเอนด์เซนเซอร์ ค่าอ่านมีลายเซ็น',
    'Official TMD alerts end to end': 'ประกาศกรมอุตุฯ ครบทั้งระบบ',
    'Province targeting, alert detail, history': 'แจ้งเตือนรายจังหวัด หน้ารายละเอียด ประวัติ',
    '“Posted notice” redesign; stale-data and clock-change fixes': 'ปรับหน้าตา “ประกาศแจ้งเตือน” ใหม่ แก้เคสข้อมูลเก่าและเวลาเครื่องเปลี่ยน',
    'Backend not on HTTPS, so nobody can be warned yet': 'แบ็กเอนด์ยังไม่มี HTTPS ตอนนี้จึงยังเตือนใครไม่ได้',
    'No push notification': 'ยังไม่มีแจ้งเตือนแบบพุช',
    'No location request at app open': 'ยังไม่ขอพิกัดตอนเปิดแอป',
    'Sensors never run on real hardware': 'เซนเซอร์ยังไม่เคยรันบนฮาร์ดแวร์จริง',
    'Guide has no expert sign-off; 191/199/1155 unconfirmed': 'คู่มือยังไม่มีผู้เชี่ยวชาญตรวจรับรอง เบอร์ 191/199/1155 ยังไม่ได้ยืนยัน',
    'Proof, honestly': 'หลักฐานจริง พูดกันตรง ๆ',
    'Flutter tests (CI set)': 'เทสต์ Flutter (ชุด CI)',
    'Backend tests': 'เทสต์แบ็กเอนด์',
    'Re-run 2026-11-23: both suites pass; flutter analyze clean': 'รันซ้ำ 23 พ.ย. 2026: ผ่านทั้งสองชุด flutter analyze คลีนไม่มีปัญหา',
    '**Not proof:** screenshots, firmware, a real phone, a live TMD run behind HTTPS': '**ยังไม่ถือเป็นหลักฐาน:** ภาพหน้าจอ เฟิร์มแวร์ มือถือจริง และการรันข้อมูลกรมอุตุฯ สดผ่าน HTTPS',
    'Simulated audit of 100 Bangkok residents: **35/100, blocked** (code-based reasoning, not user research)': 'จำลองการใช้งานกับชาวกรุงเทพฯ 100 คน: **35/100 ติดบล็อก** (ประเมินจากโค้ด ไม่ใช่วิจัยผู้ใช้จริง)',
    'What we need to unblock': 'สิ่งที่ต้องปลดล็อก',
    'Input': 'สิ่งที่ต้องมี',
    'Unblocks': 'ช่วยปลดล็อก',
    'Backend host, route, budget (Cloudflare chosen)': 'โฮสต์ เส้นทาง และงบแบ็กเอนด์ (เลือก Cloudflare แล้ว)',
    'Any real use': 'การใช้งานจริงทั้งหมด',
    'Confirm 191, 199, 1155': 'ยืนยันเบอร์ 191, 199, 1155',
    'Release': 'การปล่อยแอป',
    'Two expert reviewers for the Guide (medical, disaster management)': 'ผู้เชี่ยวชาญตรวจคู่มือ 2 คน (ด้านการแพทย์ และด้านจัดการภัยพิบัติ)',
    'App name, data controller, privacy notice': 'ชื่อแอป ผู้ควบคุมข้อมูล และประกาศความเป็นส่วนตัว',
    'Store release': 'การนำขึ้นสโตร์',
    'Yes to ask for location at launch': 'ไฟเขียวให้ขอพิกัดตอนเปิดแอป',
    'Nearest shelter on first open': 'ศูนย์พักพิงใกล้สุดตอนเปิดครั้งแรก',
    'SOS order, Danger advice line, shelter data, week-indoors guide': 'ลำดับปุ่ม SOS ข้อความแนะนำระดับอันตราย ข้อมูลศูนย์พักพิง และคู่มืออยู่บ้านทั้งสัปดาห์',
    'Panic-readiness tasks': 'งานเตรียมรับมือยามตกใจ',
    'Decide how to handle address lookup (GPS goes to OpenStreetMap)': 'เรื่องแปลงพิกัดเป็นที่อยู่ (GPS ไป OpenStreetMap)',
    'Privacy notice': 'ประกาศความเป็นส่วนตัว',
    'Blocks everything else': 'ติดตัวนี้ เลยไปต่อไม่ได้ทั้งหมด',
    'What comes next': 'ก้าวต่อไป',
    'Hosting and delivery': 'โฮสต์ส่งข้อมูล',
    'HTTPS, kill switch, live TMD run, latency table, then push': 'HTTPS สวิตช์ปิดฉุกเฉิน รันกรมอุตุฯ สด ตารางความหน่วง แล้วค่อยทำพุช',
    'Panic-readiness': 'รับมือยามตกใจ',
    'Location at launch, per-area level, SOS order, shelter status': 'ขอพิกัดตอนเปิดแอป ระดับเตือนรายพื้นที่ ลำดับ SOS และสถานะศูนย์พักพิง',
    'Trust': 'ความน่าเชื่อถือ',
    'Verified numbers, expert sign-off, privacy notice': 'เบอร์ที่ยืนยันแล้ว ผู้เชี่ยวชาญตรวจรับรอง และประกาศความเป็นส่วนตัว',
    'Sensors in the field': 'เซนเซอร์ภาคสนาม',
    'Hardware, a season beside an official gauge': 'ฮาร์ดแวร์จริง เทียบกับเครื่องวัดทางการ 1 ฤดู',
    'Reach': 'ขยายการเข้าถึง',
    'More languages, store release': 'เพิ่มภาษาอื่น และนำขึ้นสโตร์',
    'FIRST': 'ทำก่อนเลย',
    'Other hazards are out of scope by decision.': 'ตกลงกันแล้วว่าไม่ทำภัยอื่น โฟกัสแค่น้ำท่วม',
    'Future development (what we want to add)': 'แผนพัฒนาต่อในอนาคต',
    'Warn sooner': 'เตือนให้เร็วขึ้น',
    'Push notifications by province': 'แจ้งเตือนแบบพุชรายจังหวัด',
    'Location at launch, shown with its age': 'ขอพิกัดตอนเปิดแอป พร้อมบอกว่าพิกัดเก่าแค่ไหน',
    '“Home level near you” rule': 'กฎ “แสดงระดับเตือนภัยพื้นที่ใกล้คุณบนหน้าแรก”',
    'Help in the moment': 'ช่วยทันทีตอนฉุกเฉิน',
    'SOS with a chosen kind of emergency': 'ปุ่ม SOS ที่เลือกประเภทเหตุฉุกเฉินได้',
    'Report labels: trapped, medicine, evacuation': 'ป้ายกำกับรายงาน: ติดค้าง ต้องการยา ต้องการอพยพ',
    'Week-indoors guide and family “I am OK” message': 'คู่มืออยู่บ้านทั้งสัปดาห์ และข้อความ “ฉันปลอดภัยดี” หาครอบครัว',
    'Know more': 'ข้อมูลครบขึ้น',
    'Real road-flood map, not today’s demo layer': 'แผนที่น้ำท่วมถนนจริง แทนเลเยอร์เดโมตอนนี้',
    'Shelter details: open or full, pets, ramp, phone': 'รายละเอียดศูนย์พักพิง: เปิดหรือเต็ม สัตว์เลี้ยง ทางลาด เบอร์โทร',
    'Reach more people': 'เข้าถึงคนเพิ่ม',
    'Burmese, Lao and Khmer interface': 'หน้าจอภาษาพม่า ลาว และเขมร',
    'How we build': 'วิธีทำงานของเรา',
    'Test first, then code, then an independent review; safety-critical code gets the closest look': 'เขียนเทสต์ก่อน ค่อยเขียนโค้ด แล้วให้คนอื่นช่วยตรวจ โค้ดส่วนความปลอดภัยตรวจเข้มที่สุด',
    'Small commits; nothing is committed or pushed without an explicit go-ahead': 'คอมมิตทีละน้อย ไม่คอมมิตหรือพุชถ้ายังไม่ได้ไฟเขียว',
    'Work stays inside the roadmap; a new idea needs a yes before any code': 'ทำงานตามโรดแมป ไอเดียใหม่ต้องได้ไฟเขียวก่อนเริ่มเขียนโค้ด',
    'Test': 'เทสต์',
    'Code': 'โค้ด',
    'Review': 'ตรวจ',
    'The app is built. The road to real users is not.': 'ตัวแอปเสร็จแล้ว แต่ทางไปถึงผู้ใช้จริงยังไม่เสร็จ',
    'Next step: choose the hosting route, so a real warning can reach a real phone.': 'ก้าวต่อไป: เลือกเส้นทางโฮสต์ เพื่อให้คำเตือนจริงส่งถึงมือถือจริงได้',
    'Province boundaries: COD-AB (CC BY-IGO) · Official alerts: TMD CAP · Flood history: GISTDA': 'ขอบเขตจังหวัด: COD-AB (CC BY-IGO) · ประกาศทางการ: กรมอุตุฯ (TMD CAP) · ประวัติน้ำท่วม: GISTDA',
}


NOTES = {
    1: 'เป้าหมายของเราเรียบง่ายมาก คือต้องการเตือนคนไทยเรื่องน้ำท่วมให้เร็วกว่าช่องทางเดิมที่มักมาช้า และต้องยังเปิดใช้งานได้แม้ตอนสัญญาณหาย',
    2: 'ปัญหาคือประกาศเตือนภัยทางการมักมาช้า แถมไปโผล่บนหน้าจอที่ไม่มีใครดู ในขณะที่คนเจอน้ำท่วมกำลังตกใจ ถือมือถือมือเดียว แบตใกล้หมด สัญญาณอ่อนหรือไม่มีเลย เราจึงตั้งโจทย์ไว้ว่า คนที่กำลังตกใจต้องมองเห็นระดับเตือนภัยกับปุ่ม SOS ภายใน 2 วินาที โดยไม่ต้องพึ่งสัญญาณอินเทอร์เน็ต',
    3: 'ตัวแอปมี 5 หน้าหลัก หน้าแรกจะบอกระดับเตือนภัยของจุดที่คุณอยู่ มีปุ่ม SOS แบบกดค้าง และศูนย์พักพิงใกล้สุด หน้าแผนที่เปิดดูออฟไลน์ได้ ปักหมุดศูนย์พักพิงในกรุงเทพฯ ไว้ราว 110 แห่ง หน้าโทรแตะเรียกเบอร์ฉุกเฉินได้ทันที แต่ระบบจะให้ผู้ใช้เป็นคนกดโทรออกหรือกดส่งเองทุกครั้ง หน้ารายงานให้ถ่ายรูป ปักพิกัด และจดโน้ตเก็บไว้ในเครื่องเท่านั้น พร้อมแจ้งให้รู้ก่อนบันทึก ส่วนหน้าคู่มือมีวิธีปฐมพยาบาลและอพยพให้อ่านตอนออฟไลน์ โดยใช้เฉพาะข้อความที่อนุมัติแล้ว แอปตั้งค่าเริ่มต้นเป็นภาษาไทย สลับเป็นอังกฤษได้ มีโหมดกลางวันกลางคืน และยังอ่านง่ายแม้ขยายตัวอักษรใหญ่ขึ้น 1.5 เท่า',
    4: 'ทุกสถานะในแอปบอกครบทั้งไอคอน ข้อความ และสี เราไม่ใช้สีอย่างเดียว เพราะต้องเผื่อคนตาบอดสี เผื่อแสงแดดจ้า และเผื่อตอนใช้งานกลางคืน สถานะที่สำคัญที่สุดคือ “ไม่มีข้อมูล” ถ้าข้อมูลเก่า ออฟไลน์ ผิดพลาด หรือขาดหาย เราจะบอกตรง ๆ ไม่มีทางขึ้นว่าปลอดภัยทั้งที่เราไม่รู้จริง',
    5: 'ข้อมูลจะวิ่งเข้ามือถือจาก 2 ทาง ทางแรกคือเซนเซอร์ชุมชนส่งค่าที่ลงลายเซ็นยืนยันแล้วเข้ามาที่แบ็กเอนด์ Python ตัวเล็ก ๆ ทางที่สองคือเราดึงฟีดประกาศทางการของกรมอุตุฯ มาแพ็กเป็นสแนปช็อตประกาศ มือถือจะเก็บสแนปช็อตทุกชุดไว้ในเครื่องและบอกว่าเก่าแค่ไหน โดยนับอายุจากเวลาที่ติดมากับข้อมูลจริง ไม่ใช่เวลาที่เพิ่งโหลดมา ดังนั้นถ้าตัวดึงข้อมูลล่ม ข้อมูลก็จะไม่หลอกว่ายังสดใหม่ ส่วนเซนเซอร์แต่ละตัวจะลงลายเซ็นด้วยคีย์ของตัวเอง เซิร์ฟเวอร์จะคอยเช็กช่วงค่า ค่าที่กระโดดผิดปกติ และค่าที่ค้าง ถ้าเซนเซอร์เงียบไปหรือเพี้ยน แอปจะขึ้นว่า “ไม่ทราบ” ทันที',
    6: 'เรามีกฎเหล็ก 4 ข้อที่ไม่มีข้อยกเว้น ข้อแรก ต้องมีประกาศทางการเท่านั้นถึงจะยกระดับเตือนภัยได้ ข้อสอง เซนเซอร์จะติดป้ายชัดเจนว่าเป็นแค่ค่าที่วัดได้ ไม่ใช่เครื่องวัดทางการ และตัวแอปจะไม่ออกคำเตือนเองหรือสั่งอพยพเด็ดขาด ข้อสาม เราไม่แก้ข้อความด้านความปลอดภัยเอง ของใหม่ต้องติดป้าย DRAFT ไว้จนกว่าจะได้รับอนุมัติ ข้อสี่ คีย์ทั้งหมดอยู่บนเซิร์ฟเวอร์ ส่วนพิกัด GPS อยู่แค่ในมือถือ ยกเว้นจะได้รับอนุญาตให้ส่ง นอกจากนี้เรายังเลี่ยงหน้าตาหรือชื่อที่ทำให้เข้าใจผิดว่าเป็นหน่วยงานรัฐ และไม่เพิ่มแพ็กเกจหรือบริการใหม่ถ้ายังไม่ได้ไฟเขียว ส่วนเซนเซอร์ชุมชนจะยังไม่นำมายกระดับเตือนภัยของพื้นที่ จนกว่าจะเก็บข้อมูลเทียบกับเครื่องวัดทางการครบ 1 ฤดู',
    7: 'มาดูความจริงฝั่งขวา ตัวแอปกับเซิร์ฟเวอร์เราสร้างและเทสต์เสร็จแล้วก็จริง แต่แบ็กเอนด์ยังไม่ได้ขึ้น HTTPS ตอนนี้จึงยังส่งคำเตือนให้ใครไม่ได้จริง ๆ แจ้งเตือนแบบพุชก็ยังไม่มี ยังไม่ขอพิกัดตอนเปิดแอป เซนเซอร์ยังไม่เคยรันบนฮาร์ดแวร์จริง คู่มือยังไม่มีผู้เชี่ยวชาญตรวจรับรอง และเบอร์ 191, 199, 1155 ก็ยังไม่ได้รับการยืนยัน',
    8: 'ฝั่งเทสต์เราผ่านหมด เทสต์ Flutter 599 รายการ เทสต์แบ็กเอนด์ 134 รายการ เพิ่งรันซ้ำเมื่อ 23 พ.ย. 2026 ผ่านครบทุกตัว และตัววิเคราะห์โค้ดก็ไม่เจอปัญหา แต่เราต้องพูดตรง ๆ ว่าแค่นี้ยังไม่ถือเป็นหลักฐานว่าผลิตภัณฑ์ใช้งานได้จริง เรายังขาดภาพหน้าจอ เฟิร์มแวร์ การลองบนมือถือจริง และการรันรับข้อมูลกรมอุตุฯ สดผ่าน HTTPS เรายังลองจำลองการใช้งานกับชาวกรุงเทพฯ 100 คน ได้คะแนนแค่ 35 จาก 100 คือติดบล็อก ซึ่งตัวเลขนี้ประเมินจากโค้ด ไม่ใช่วิจัยผู้ใช้จริง และเรายังต้องนำไปลองกับคนจริงอีก 5 คนบนมือถือ เหตุผลที่คะแนนต่ำก็เพราะรุ่นนี้ยังไม่มีช่องทางส่งคำเตือนไปถึงมือผู้ใช้จริง',
    9: 'แถวแรกคือคอขวดที่ติดทุกอย่างอยู่ ถ้ายังไม่มีโฮสต์ เส้นทาง และงบของแบ็กเอนด์ ก็ใช้งานจริงไม่ได้ ตอนนี้เราเลือก Cloudflare ไว้แล้ว แต่ยังไม่ได้สรุปเส้นทาง หลังจากนั้นต้องยืนยันเบอร์ฉุกเฉิน 3 เบอร์ หาผู้เชี่ยวชาญช่วยตรวจคู่มือ 2 คน สรุปชื่อแอปกับประกาศความเป็นส่วนตัว ให้ไฟเขียวเรื่องขอพิกัดตอนเปิดแอป สรุปเนื้อหาเตรียมรับมือยามตกใจ และตัดสินใจเรื่องการแปลงพิกัดเป็นที่อยู่เพราะมีการส่ง GPS ไปที่ OpenStreetMap จริง ๆ เรามีเรื่องต้องตัดสินใจทั้งหมด 14 เรื่อง แต่ 7 ข้อนี้สำคัญที่สุด',
    10: 'เราต้องเริ่มที่เรื่องโฮสต์ก่อนเลย เพราะถ้ายังไม่มีแบ็กเอนด์ HTTPS ที่รันจริง ก็เตือนใครไม่ได้ พอมีแล้วถึงจะวัดได้ว่าตั้งแต่ “ฟีดส่งออก” จนถึง “เด้งขึ้นบนมือถือ” ใช้เวลาหน่วงแค่ไหน จากนั้นค่อยไล่ทำเรื่องรับมือยามตกใจ ความน่าเชื่อถือ นำเซนเซอร์ลงพื้นที่จริง และขยายการเข้าถึงให้กว้างขึ้น ส่วนเรื่องภัยพิบัติอื่น ๆ เราตกลงกันแล้วว่าจะยังไม่ทำ โฟกัสแค่น้ำท่วมก่อน',
    11: 'ข้อแรกคือช่องโหว่ที่ใหญ่ที่สุดและเป็นหัวใจของปัญหา เพราะแอปเตือนภัยที่ต้องให้คนเปิดหน้าจอค้างไว้ใช้งานจริงไม่ได้ผล มีหนึ่งอย่างที่ทำเสร็จแล้วคือหน้า SOS จะเปิดขึ้นมาทันทีแล้วค่อยเติมที่อยู่ทีหลัง ส่วนที่เหลือบนสไลด์นี้ต้องรอการตัดสินใจหรือรอข้อความที่อนุมัติก่อนถึงจะลงมือทำ และเรายังไม่ได้รับปากว่าจะทำครบทุกข้อ สำหรับสีถนนน้ำท่วมตอนนี้เป็นแค่เดโม ใช้ข้อมูลสุ่ม ข้อความยังเป็นร่าง และยังไม่มีแหล่งข้อมูลรายถนนจริง อย่าเพิ่งนำไปอ่านเป็นน้ำท่วมสด ส่วนศูนย์พักพิงตอนนี้มี 111 แห่งในระบบ แต่มีเบอร์โทรแค่ 19 แห่ง และยังไม่มีที่ไหนบอกสถานะเปิดหรือเต็ม ภัยอื่นยังไม่อยู่ในขอบเขต',
    12: 'เล่าเรื่องวิธีทำงานสั้น ๆ เราเขียนเทสต์ก่อน ค่อย ๆ ทำทีละก้าวเล็ก ๆ แล้วให้คนอื่นตรวจก่อนไปต่อ จะไม่มีการคอมมิตหรือพุชโค้ดถ้ายังไม่ได้ไฟเขียว และถ้ามีไอเดียใหม่ก็ต้องขอไฟเขียวก่อนเริ่มเขียนโค้ด สไลด์นี้เป็นส่วนเสริม ถ้าคนฟังไม่ใช่สายเทคนิคสามารถข้ามได้เลย',
    13: 'สรุปสั้น ๆ ตัวแอปทำเสร็จแล้ว แต่ทางที่จะส่งไปถึงมือผู้ใช้จริงยังไม่เสร็จ ก้าวต่อไปมีก้าวเดียวคือเลือกเส้นทางโฮสต์ เพื่อให้คำเตือนจริงส่งไปถึงมือถือจริงได้',
}


def _s(runs):
    """runs -> source string, ** around bold runs unless every run is bold."""
    allb = all(st.get("b") for _, st in runs)
    return "".join(t if allb or not st.get("b") else "**" + t + "**" for t, st in runs), allb


def build_th():
    S = build()
    miss = []

    def tr(x):
        if x not in TH:
            miss.append(x)
            return x
        return TH[x]

    def walk(els):
        for e in els:
            if e["t"] == "text":
                paras = []
                for runs in e["paras"]:
                    src, allb = _s(runs)
                    paras.append(_runs(tr(src), dict(b=allb)))
                e["paras"] = paras
            elif e["t"] == "table":
                e["rows"] = [[tr(c) for c in r] for r in e["rows"]]
            elif e["t"] == "grp":
                walk(e["kids"])

    for s in S:
        walk(s["els"])
        if s.get("title"):
            s["title"] = tr(s["title"])
        s["notes"] = NOTES[s["n"]]
    return S, miss


if __name__ == "__main__":
    S, miss = build_th()
    print(len(S), "slides; untranslated:", len(miss))
    for m in sorted(set(miss)):
        print("  ", m)
    for p in check_deck(S):
        print(p)
