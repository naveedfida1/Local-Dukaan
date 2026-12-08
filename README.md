# LocalDukan

**A Hyperlocal Marketplace for Neighborhood Retail in Pakistan**

<p align="center">
  <img src="docs/assets/logo-banner.png" alt="LocalDukan Banner" width="600" />
</p>

<p align="center">
  Connecting local vendors with nearby customers through a unified digital marketplace.
</p>

---

## Overview

LocalDukan is a hyperlocal commerce platform designed to bring Pakistan's neighborhood retail businesses online. It connects households with nearby independent vendors, including vegetable sellers, milk suppliers, butchers, grocery stores, and other local service providers.

The platform provides customers with a centralized shopping experience while giving vendors the tools to manage their businesses digitally.

A core part of LocalDukan is its **Zero-Tech Vendor Relay System**, which allows vendors with limited digital literacy or access to technology to participate in the marketplace without requiring them to operate a smartphone application.

## Core System

### Zero-Tech Vendor Relay

LocalDukan supports two vendor operating models to accommodate different levels of digital literacy.

| Operating Model | Target Users | Workflow |
|---|---|---|
| Self-Service | Digitally capable vendors | Vendors manage their shops, inventory, and incoming orders through the vendor workspace. |
| Managed Service | Vendors with limited digital access | LocalDukan administrators manage the shop and inventory. Incoming orders are communicated through WhatsApp, with Twilio-based voice fallback. |

This approach allows traditional neighborhood businesses to participate in digital commerce without requiring additional technical infrastructure or training.

## Features

### Customer Workspace

- OTP-based authentication.
- GPS-based discovery of nearby vendors.
- Product search and filtering.
- Shopping cart and checkout.
- Multiple payment options, including JazzCash, EasyPaisa, and Cash on Delivery.
- Order status tracking.
- Customer ratings and reviews.
- Direct calling to the assigned delivery rider through order tracking.

### Vendor Workspace

- Shop profile management.
- Product catalog and inventory management.
- Order acceptance and rejection.
- Order status updates.
- Sales reports and business analytics.

### Administration

- Vendor registration and onboarding.
- Vendor operating model assignment.
- Order monitoring and management.
- Managed vendor inventory and shop administration.
- Revenue and commission reporting.
- WhatsApp-based vendor order relay management.

### Unified Application

Customer, vendor, and administrator workspaces are integrated into a single Flutter application.

Each role has its own authentication flow, navigation structure, and workspace. Users are directed to the appropriate interface based on their account role.

## Technology Stack

| Layer | Technology |
|---|---|
| Frontend | Flutter |
| Backend | Node.js, Express.js |
| Database | Firebase Firestore |
| Authentication | Firebase Authentication |
| File Storage | Firebase Storage |
| Maps and Location | Google Maps Platform |
| Payments | JazzCash, EasyPaisa |
| Messaging | WhatsApp Business API |
| Voice Fallback | Twilio |
| Push Notifications | Firebase Cloud Messaging |

## System Architecture

The platform follows a client-server architecture. The Flutter application communicates with a Node.js backend through REST APIs. Firebase services handle authentication, data persistence, and file storage.

```mermaid
flowchart TB
    subgraph CLIENT["Presentation Layer"]
        APP["Flutter Application"]
        C["Customer Workspace"]
        V["Vendor Workspace"]
        A["Admin Workspace"]
        APP --- C
        APP --- V
        APP --- A
    end

    subgraph SERVER["Application Layer"]
        API["Node.js / Express.js API"]
        RELAY["Vendor Relay Module"]
        API --- RELAY
    end

    subgraph FIREBASE["Data and Authentication"]
        DB[("Cloud Firestore")]
        AUTH["Firebase Authentication"]
        STORAGE["Firebase Storage"]
        FCM["Firebase Cloud Messaging"]
    end

    subgraph EXTERNAL["External Integrations"]
        MAPS["Google Maps"]
        PAY["JazzCash / EasyPaisa"]
        WA["WhatsApp Business API"]
        TW["Twilio"]
    end

    APP <-->|HTTPS / REST| API
    API <--> DB
    API <--> AUTH
    API <--> STORAGE
    API --> FCM
    APP --> MAPS
    API --> PAY
    RELAY --> WA
    RELAY --> TW
```

## Getting Started

### Prerequisites

Make sure the following tools are installed:

- Flutter SDK 3.x or later
- Dart SDK
- Node.js 18.x or later
- npm 9.x or later
- Firebase project and Firebase CLI
- Android Studio or VS Code
- Android SDK (for Android development)

### 1. Clone the Repository

```bash
git clone https://github.com/naveedfida1/Local-Dukaan.git

cd Local-Dukaan
```

### 2. Configure the Backend

Navigate to the backend directory:

```bash
cd backend
```

Create your environment configuration:

```bash
cp .env.example .env
```

Update the `.env` file with the required Firebase, WhatsApp Business API, and Twilio credentials.

Install dependencies and start the development server:

```bash
npm install
npm run dev
```

### 3. Configure the Flutter Application

Open another terminal and navigate to the unified application:

```bash
cd customer_app
```

Install Flutter dependencies:

```bash
flutter pub get
```

Run the application:

```bash
flutter run
```

### 4. Access the Application

After the splash screen, select one of the available roles:

- Customer
- Vendor
- Administrator

Each role has a separate demo phone number.

For local development without Firebase configuration, use the demo OTP:

```text
123456
```

**Development Note:** The current unified application resides in `customer_app`. The older `vendor_app` and `admin_panel` directories are retained as earlier prototypes and are not required to run the unified application.

## Project Team

| Contributor |
| **Muhammad Mahad Ashan** |
| **Muhammad Naveed** |

**Project Supervisor**

Dr. Muhammad Adnan  
Assistant Professor, Riphah International University, Lahore.

## Academic Context

LocalDukan is being developed as a Final Year Project (FYP) at **Riphah International University, Lahore, Pakistan**.

The project explores the application of digital commerce technologies to Pakistan's informal neighborhood retail sector, with particular emphasis on accessibility for vendors with limited digital literacy.

---

<p align="center">
  <sub>LocalDukan | Lahore, Pakistan</sub>
</p>
