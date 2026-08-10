# Mobile Shop Manager

Second-Hand Mobile Shop Management, Inventory, QR & Billing System.

A **Windows desktop** application that runs **entirely offline** — all data
lives in local Hive boxes on the machine. No Firebase, no cloud database,
no network calls anywhere in the app.

---

## Running it in VS Code

### 1. Prerequisites

| Requirement | Notes |
|---|---|
| Flutter SDK 3.44.6+ (Dart 3.12.2+) | `flutter --version` |
| Visual Studio **Build Tools 2022** with the *Desktop development with C++* workload | Required to compile Windows desktop apps |
| VS Code + the **Flutter** extension | Includes the Dart extension |

Check everything is in place — you want `[√] Visual Studio`:

```bash
flutter doctor
```

If that line shows `[!]`, install the C++ toolchain from an **Administrator**
terminal:

```bash
winget install --id Microsoft.VisualStudio.2022.BuildTools --override "--quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
```

> Close the Visual Studio Installer window first — if it is open it locks its
> own folder and the install fails with exit code 5002.

### 2. Open and run

```bash
flutter pub get
```

Open the project folder in VS Code, then either:

- Press **F5** (or *Run → Start Debugging*), choosing **Windows** as the
  device from the status bar, or
- Run it from the terminal:

```bash
flutter run -d windows
```

Debug mode gives hot reload (`r` in the terminal, or just save in VS Code),
which is the fast way to work — a release build takes ~35s, a hot reload is
instant.

### 3. Building a release

```bash
flutter build windows --release
```

Output: `build\windows\x64\runner\Release\`

To deploy to another PC, copy the **whole `Release` folder** — `flutter_week1.exe`
needs the DLLs and the `data\` folder beside it. No installer is required, and
the target machine does not need the Flutter SDK.

---

## First launch

1. **Staff login:** `staff@shop.local` / `staff123`
2. **Sidebar → Admin.** A randomly generated admin password is shown **once** —
   write it down. There is no default password in the code and no recovery.
   Change it under Admin → Settings.
3. **Settings → Shop Settings.** Set your shop name, address and phone; these
   print on every bill.
4. **Settings → Printer Settings.** Select your label printer and your 80mm
   thermal printer from the dropdowns, set the label size to match your roll,
   and run **Test Print** on both.

---

## Daily workflow

**Taking a handset into stock**

Mobile Stock → Add Mobile → fill the required fields → **Save & Generate QR**
→ print → stick the label on the phone.

Only seven fields are required: IMEI 1, brand, model, variant, colour, purchase
price and selling price. Battery health, condition, accessories, warranty and
the rest are optional.

**Selling**

New Bill → scan the sticker. The scanner is an HID keyboard-wedge device and
the screen captures it wherever focus is, so there is no box to click into
first. Enter the customer's phone (optional), choose a payment method, then
**Complete Sale** — the receipt prints and the handset is marked SOLD
automatically.

---

## How it is put together

```
lib/
├── models/       Mobile, Bill, BillItem, Customer, StockTransaction, …
├── providers/    State (provider package)
├── screens/      auth · home · mobile · billing · customers · admin · settings
├── services/
│   ├── database/ Hive persistence, internal-ID allocation, IMEI uniqueness
│   ├── qr/       Offline QR generation + printable label layout
│   ├── printing/ Windows printer discovery, QR labels, 80mm receipts
│   ├── scanner/  HID keyboard-wedge scanner capture
│   ├── billing/  Bill maths and bill numbering
│   ├── admin/    PBKDF2 auth, profit calculations
│   ├── pdf/      A4 invoice
│   └── backup/   JSON backup and restore
├── widgets/      Reusable UI
├── theme/ utils/ routes/
```

### Design notes

**Each handset is one record, not a product with a quantity.** Five iPhone 13s
are five `Mobile` records with five internal IDs, five IMEIs and five
independent prices and conditions. Selling one marks that exact record sold.

**Internal IDs (`MOB-000127`) are allocated by the app** from a stored counter
and can never be typed by a user. The ID is the QR payload — nothing else is
encoded, so re-pricing a handset never invalidates its printed sticker.

**Printers are never hard-coded.** `Printing.listPrinters()` populates the
dropdowns and the chosen names are stored in settings, so swapping either
printer is a settings change rather than a code change.

**Financial data is gated structurally.** `DashboardProvider` has no profit
getters at all, and every figure on `AdminProvider` returns zero while locked.
A staff screen cannot leak profit or purchase cost, because the getter does not
exist on the object it holds.

---

## Data and backups

Everything is stored in:

```
C:\Users\<you>\Documents\MobileShopManager\
```

Nothing is in the cloud, which is what keeps the app offline — but it also
means a failed disk takes the shop's whole history with it. Use
**Settings → Backup & Restore** regularly and copy the backup file to a USB
drive. Backups never overwrite each other (filenames carry a timestamp), and a
restore always shows what is in the file and takes a safety copy of your
current data first.

---

## Tests

```bash
flutter analyze   # no issues
flutter test      # 136 tests
```

Coverage focuses on the parts where a bug costs money: bill arithmetic, profit
and stock valuation, internal-ID allocation, IMEI uniqueness, and the
scan-to-bill status rules.
