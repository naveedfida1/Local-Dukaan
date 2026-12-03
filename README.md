# 🏪 LocalDukan

<p align="center">
  <img src="docs/assets/logo-banner.png" alt="LocalDukan Banner" width="600"/>
</p>

<p align="center">
  <strong>A Hyperlocal Marketplace Connecting Local Vendors to Customers</strong>
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#tech-stack">Tech Stack</a> •
  <a href="#architecture">Architecture</a> •
  <a href="#getting-started">Getting Started</a> •
  <a href="#screenshots">Screenshots</a>
</p>

---

## 📋 About

LocalDukan digitizes Pakistan's informal neighborhood retail sector by connecting households with nearby vendors — such as **sabzi wala** (vegetable sellers), **doodh wala** (milk suppliers), **qasai** (butchers), and **kiryana stores** — through a mobile app with doorstep delivery.

### 🚀 Key Innovation: Zero-Tech Vendor Relay System

| Model | For | How It Works |
|-------|-----|-------------|
| **Self-Service** | Literate vendors | Vendors manage their shop, products, and orders through the vendor workspace |
| **Managed Service** | Illiterate vendors | LocalDukan manages their shop; orders relayed via WhatsApp or phone call |

---

## ✨ Features

### One Role-Based App
- 📱 One Flutter app for customers, vendors, and administrators
- 🔐 Role-specific login with a separate demo phone number for each role
- 🧭 Customers, vendors, and admins are routed to their own workspaces
- ☎️ Customers can call their assigned rider from order tracking; no vendor or WhatsApp calls

### Customer Workspace
- 📱 OTP-based login
- 📍 GPS-based nearby vendor discovery
- 🔍 Search & filter products
- 🛒 Cart management & checkout
- 💳 Multiple payment methods (JazzCash, EasyPaisa, COD)
- 📦 Real-time order tracking
- ⭐ Ratings & reviews

### Vendor Workspace (Self-Service)
- 🏪 Shop profile management
- 📦 Product & stock management
- 📋 Order management (accept/reject/status updates)
- 📊 Sales reports & analytics

### Admin Workspace
- 👥 Vendor onboarding & model assignment
- 📦 Order monitoring & management
- 🏪 Managed vendor shop/stock management
- 📊 Revenue & commission reports
- 📱 WhatsApp relay management

---

## 🛠 Tech Stack

| Component | Technology |
|-----------|-----------|
| **Customer, Vendor & Admin App** | Flutter (Android, iOS & Web) |
| **Backend API** | Node.js + Express.js |
| **Database** | Firebase Firestore |
| **Authentication** | Firebase Auth (OTP) |
| **File Storage** | Firebase Storage |
| **Maps** | Google Maps Platform |
| **Payments** | JazzCash + EasyPaisa |
| **Vendor Relay** | WhatsApp Business API + Twilio |
| **Notifications** | Firebase Cloud Messaging |

---

## 🏗 Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    PRESENTATION LAYER                        │
│  ┌────────────────────────────────────────────────────────┐   │
│  │ One Flutter App: Customer • Vendor • Admin Workspaces  │   │
│  └──────────────────────────┬─────────────────────────────┘   │
│                             │ HTTPS / REST API                 │
├──────────────────────┼──────────────────────────────────────-─┤
│               APPLICATION LAYER                               │
│  ┌───────────────────┴───────────────────────┐                │
│  │         Node.js + Express Backend          │                │
│  │  ┌─────────────────────────────────────┐  │                │
│  │  │      Vendor Relay Module            │  │                │
│  │  │  (WhatsApp API + Twilio Fallback)   │  │                │
│  │  └─────────────────────────────────────┘  │                │
│  └───────────────────┬───────────────────────┘                │
├──────────────────────┼────────────────────────────────────────┤
│                 DATA LAYER                                    │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐    │
│  │   Firestore   │  │   Firebase   │  │    Firebase      │    │
│  │  (Database)   │  │   Storage    │  │      Auth        │    │
│  └──────────────┘  └──────────────┘  └──────────────────┘    │
├───────────────────────────────────────────────────────────────┤
│               EXTERNAL SERVICES                               │
│  Google Maps • JazzCash • EasyPaisa • WhatsApp API • Twilio   │
└───────────────────────────────────────────────────────────────┘
```

---

## 🚀 Getting Started

### Prerequisites

- **Flutter** >= 3.x
- **Node.js** >= 18.x
- **npm** >= 9.x
- **Firebase CLI**
- **Android Studio** / **Xcode** (for mobile development)

### 1. Clone the Repository

```bash
git clone https://github.com/naveedfida1/Local-Dukaan.git
cd Local-Dukaan
```

### 2. Backend Setup

```bash
cd backend
cp .env.example .env
# Edit .env with your Firebase, WhatsApp, Twilio credentials
npm install
npm run dev
```

### 3. Run the Unified App
```bash
cd customer_app
flutter pub get
flutter run
```

After the splash screen, choose **Login as Customer**, **Login as Admin**, or
**Login as Vendor**. Each role has a separate demo number; use OTP `123456`
when running without Firebase configuration. The other role workspaces are
inside this same Flutter app. The older standalone `vendor_app` and
`admin_panel` folders are retained as prototypes and are not needed to run it.

---

## 📸 Screenshots

> Screenshots will be added after development completion.

---

## 👥 Team

| Name | Role |
|------|------|
| **Muhammad Naveed** | Technical Development |
| **Muhammad Mahad Ashan** | Product Strategy & Business |

**Supervisor:** Dr. Muhammad Adnan — Assistant Professor, Riphah International University, Lahore

---

## 📄 License

This project is developed as a Final Year Project at **Riphah International University, Lahore**.

---

<p align="center">
  Made with ❤️ in Lahore, Pakistan
</p>
