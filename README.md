# Sanskrutam Women's Hospital — Website

## 📁 Files
- `index.html` — Complete website (all-in-one: HTML + CSS + JS)
- `schema.sql` — MySQL database schema for backend integration

---

## 🚀 How to Use

### 1. Quick Start (Static)
Simply open `index.html` in a browser. Place all image/video files in the same folder:
- `logo.webp`
- `Dr. axay .jpeg`
- `Dr. snehal.jpeg`
- All `.mp4` video files

### 2. Features Included
| Feature | Status |
|---|---|
| Responsive multi-section website | ✅ |
| AI Chatbot (Claude-powered) | ✅ |
| Appointment booking with slot picker | ✅ |
| WhatsApp appointment confirmation | ✅ |
| Admin dashboard (login: admin/admin123) | ✅ |
| No double-booking (slot locking) | ✅ |
| Videos gallery | ✅ |
| Google Maps embed | ✅ |
| SEO meta tags | ✅ |
| Floating WhatsApp button | ✅ |
| Scroll-to-top button | ✅ |
| Mobile responsive nav | ✅ |
| Particle background animation | ✅ |

### 3. Admin Panel
- Click **🔐 Admin** button (bottom-left)
- Login: `Axay` / `Axay@134u`
- Features: View/filter/approve/reject appointments, add doctors, analytics

### 4. AI Chatbot
The chatbot uses the Claude API. It answers questions about:
- Hospital timings & location
- Services & doctors
- Appointment help
- Redirects to WhatsApp when needed

### 5. Database (Optional Backend)
Run `schema.sql` on MySQL/MariaDB to set up:
```bash
mysql -u root -p < schema.sql
```
Tables: `patients`, `doctors`, `appointments`, `admin_users`, `blocked_slots`

### 6. Appointment data
Appointments are stored in browser `localStorage` (client-side).  
For production, connect to the SQL backend via a PHP/Node.js/Python API.

---

## 📞 Hospital Contact
- **Phone:** +91 95860 00966
- **Address:** 2nd Floor, Sarthana Business Hub, Above Zudio, Sarthana Jakatnaka, Surat – 395006

© 2026 Sanskrutam Women's Hospital
