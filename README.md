# ✦ Type AI – Keyboard Assistant for Android

[![Get it on Google Play](https://img.shields.io/badge/Google%20Play-Get%20it%20on-brightgreen?style=for-the-badge&logo=google-play)](https://play.google.com/store/apps/details?id=com.drdwarfstudios.ai_keyboard)

An AI-powered Android keyboard that brings intelligence and productivity right where you type.  
Ever been filling out a form and needed to ask AI something? You switch apps, get your answer, come back… and boom! Your form reloads. Especially frustrating on low-RAM devices. **Type AI solves this!**

---

# ✨ Features

## ✦ Built-in AI Chat

Chat with AI (powered by Anthropic’s Claude) directly inside your keyboard. 
- No app switching required
- One-tap paste to insert AI responses into your active text field
- Persistent session chat history

---

## 📋 100-Item Clipboard

Store up to 100 copied items right inside your keyboard with no automatic expiry.
- Instant access to recent copies
- Clean and distraction-free clipboard history management
- One-tap paste into any app

---

## ☁️ Cloud Sync Notes

Save and access your notes directly from your keyboard, backed securely by Supabase.
- Create, view, and manage notes on the go
- Seamless cloud synchronization across your devices
- Instant insertion into any text field

---

## 📷 Scan Screen (OCR)

Extract and copy text directly from your screen instantly.
- Powered by on-device Google ML Kit text recognition
- Processes 100% locally on your device with immediate frame deletion
- Full respect for Android system security flags (`FLAG_SECURE`)

---

## ⚡ One-Click Access

Get text, notes, and AI responses into your text field with a single tap.
- Switch between keyboard, notes, and AI panels effortlessly
- Less app switching. Less frustration. More productivity.

---

# 🚀 How to Setup & Use

1. **Download & Install:** Download [Type AI](https://play.google.com/store/apps/details?id=com.drdwarfstudios.ai_keyboard) from the Google Play Store.
2. **Account Setup:** Open the app and log in or sign up.
3. **Enable Keyboard:** Tap the **"Enable Keyboard"** button in the app, which will take you directly to your device's keyboard settings. Toggle **Type AI** ON.
4. **Set as Default / Switch:** Make Type AI your default keyboard or easily switch to it using the keyboard switcher icon provided by Android whenever you type.

---

# 🔒 Privacy & Security

- **Controlled AI Sharing:** Text is sent to Claude only when you tap the "Send to AI" button or submit a prompt in the AI Chat Panel.
- **On-Device OCR:** Screen text scanning processes locally on your device. Captured frames are immediately deleted from RAM and never stored or sent to remote servers.
- **No Data Selling:** We do not sell your typed text, clipboard content, notes, screen captures, or AI chat conversations.
- **Secure Cloud Storage:** User authentication and cloud notes/clipboard syncing are secured via Supabase with HTTPS/TLS encryption.

---

# 🛠️ Tech Stack

- Kotlin
- Supabase (Auth & Cloud Database)
- Anthropic Claude API
- Google ML Kit (On-Device OCR)
- Android Input Method Framework (IME)

---

# 🎯 Purpose

Type AI was built to solve the friction of multitasking on mobile devices.

Instead of constantly switching between apps to fetch information or ask AI, the app focuses on:
- In-place productivity
- Seamless AI integration
- Smart clipboard & note management
- Zero friction workflows

---

# 🚀 Planned Improvements

- AI task prioritization and summaries
- Rich text formatting support
- Multi-language translation support
- Custom themes and accent colors
- Advanced OCR capabilities for handwriting and multiple scripts
- Offline mode enhancements with local caching
