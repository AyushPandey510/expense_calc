# XpenseCalc 💰

A comprehensive Flutter Android app that automatically reads bank SMS messages, parses transaction details, and provides detailed spending analysis with beautiful charts and graphs.

## ✨ Features

### 🔍 Smart SMS Reading
- **Automatic SMS Detection**: Reads bank SMS messages from your phone
- **Intelligent Parsing**: Extracts transaction amounts, types, dates, and bank information
- **Multi-Bank Support**: Works with major Indian banks (SBI, HDFC, ICICI, AXIS, PNB, BOB, Kotak, IDBI, Union, Canara, Federal, Paytm, YONO, etc.)
- **Smart Filtering**: Automatically rejects promotional offers, OTP alerts, and balance-only messages
- **Flexible Sync Ranges**: Sync recent messages (7 days), last 90/180 days, or scan your full SMS history
- **UPI Aware**: Handles UPI payment messages and merchant/payee transactions
- **Deduplication**: Unique index on `(sender, message)` so re-syncing never creates duplicates

### 🏷️ Labels & Categories
- **Categorize Transactions**: Assign labels (Food, Travel, Rent, Salary…) to any transaction
- **Label Picker**: Searchable picker with assigned/unassigned sections and create-new
- **Label Analytics**: Spending distribution, per-label breakdown, and label insights

### 📊 Advanced Analytics
- **Spending Breakdown**: View total spending by bank, label, and time period
- **Date Range Filtering**: Custom date picker with quick options
- **Visual Charts**: Beautiful fl_chart graphs showing spending patterns
- **Label Insights**: Labels used, labeled transactions, and average spend per label
- **PDF Reports**: Generate and share a formatted spending analysis report

### 💱 Transactions
- **List & Grid Views**: Toggle between list and grid layouts
- **Filters**: Filter by income/expense and other criteria
- **Manual Entry**: Add income or expense transactions manually
- **PDF Export**: Share a formatted transaction report
- **Full Control**: Delete individual transactions or all data

### 🎨 User Experience
- **Animated Splash Screen**: Native splash bridge with an animated loader
- **Floating Bottom Navigation**: Home, Transactions, Analytics, and Settings tabs
- **Swipe Navigation**: Swipe between tabs with a 360° spin transition
- **Dark & Light Themes**: System default, light, or dark mode — all colors centralized in one palette
- **Double-Back to Exit**: Press back twice to exit the app
- **Permission Management**: Friendly guidance when SMS permission is denied or blocked

### 💾 Data Management
- **Local Database**: SQLite storage for all transaction data
- **Offline Support**: Works entirely without an internet connection
- **Data Persistence**: All data saved locally on device
- **Batch Operations**: Efficient batch inserts for large datasets

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (3.9.0 or higher)
- Android Studio or VS Code
- Android device or emulator (API level 21+)

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd expense_calc
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

### Building APK

```bash
flutter build apk --release
```

The APK will be generated at `build/app/outputs/flutter-apk/app-release.apk`

## 📱 Usage

### First Time Setup
1. **Launch the app** on your Android device
2. **Grant SMS permissions** when prompted
3. **Tap "Sync SMS Data"** and choose a sync range (recent, 90/180 days, or all SMS)
4. **View your transactions** in the main dashboard

### Navigation
- **Home**: Overview, sync controls, and monthly trend
- **Transactions**: Detailed list/grid of all transactions with labels and filters
- **Analytics**: Spending charts, bank and label breakdowns, PDF report sharing
- **Settings**: Theme picker, sync now, and clear all data

### Features Overview
- **Automatic Processing**: Bank SMS are automatically parsed and categorized
- **Manual Entry**: Add income/expense transactions manually if needed
- **Labels**: Tap any transaction to assign or edit its category label
- **Date Filtering**: Analyze spending for specific time periods
- **Bank-wise Analysis**: See spending breakdown by bank
- **Reports**: Share polished PDF reports from Analytics and Transactions

## 🏗️ Architecture

### Project Structure
```
lib/
├── main.dart                     # App entry, theming, main navigation shell
├── models/
│   └── transaction.dart          # Transaction data model
├── theme/
│   └── app_colors.dart           # Centralized light/dark color palette
├── services/
│   ├── sms_service.dart          # SMS reading, filtering, and parsing
│   ├── database_service.dart     # SQLite database operations
│   └── theme_service.dart        # Persisted theme mode (light/dark/system)
└── screens/
    ├── splash_screen.dart        # Animated splash with native splash bridge
    ├── home_screen.dart          # Dashboard and sync controls
    ├── transactions_screen.dart  # Transaction list/grid with labels & PDF export
    ├── analysis_screen.dart      # Analytics, charts, and PDF report
    ├── settings_screen.dart      # Theme, sync, and data management
    ├── manual_entry_sheet.dart   # Manual income/expense entry
    └── wallets_screen.dart       # Wallets (coming soon)

android/
└── app/src/main/
    ├── AndroidManifest.xml       # Permissions and app config
    └── kotlin/com/example/expense_calc/
        ├── MainActivity.kt       # Flutter activity with SMS plugin
        └── SmsPlugin.kt          # Native SMS reading via content provider
```

### Key Components

#### SMS Service (`lib/services/sms_service.dart`)
- Platform channel communication with Android
- Multi-stage SMS parsing pipeline:
  1. Bank sender/body detection
  2. Promotional & OTP message rejection
  3. Amount extraction with balance/ref-context stripping
  4. Debit/credit type determination (including UPI payee heuristics)
  5. Real date extraction from message body with timestamp fallback
  6. Bank identification
- Permission request and deep-link to system settings

#### Database Service (`lib/services/database_service.dart`)
- SQLite database operations
- Transaction CRUD operations
- Batch insert for performance
- Aggregations: total spending, spending by bank/label, label stats
- Date range queries for analytics
- Unique `(sender, message)` dedup index

#### Theme System (`lib/theme/app_colors.dart`)
- Single source of truth for every color used across the app
- Light and dark palettes defined once; Flutter picks the right one
- Accessible anywhere via `context.colors.xxx`

#### Android Native Code (`android/app/src/main/kotlin/`)
- **SmsPlugin.kt**: Reads SMS from the Android content provider with date-range filtering
- **MainActivity.kt**: Integrates SMS plugin with Flutter
- `days` argument controls the look-back window (0 = full history)

## 🔧 Technical Details

### SMS Parsing Logic
The app uses sophisticated regex patterns to parse various bank SMS formats and rejects noise:

```dart
// Example amount extraction (balance/ref context stripped first)
RegExp amountRegex = RegExp(
  r'(?:rs\.?|inr|₹)\s*(\d+(?:,\d{3})*(?:\.\d{2})?)',
  caseSensitive: false,
);
```

### Supported SMS Formats
- **BOB**: `Rs.40.00 Dr. from A/C XXXXXX5916...`
- **SBI**: `Rs.500.00 credited to A/c ...1234`
- **HDFC**: `Debited INR 250.00 from A/c ...5678`
- **ICICI**: `Rs.1000.00 debited from account`
- **UPI**: `₹120.00 debited to PAYTM... via UPI`

### Rejected Messages
- Promotional SMS (offers, cashback, loans, lotteries, T&C)
- OTP / verification messages
- Balance-only or ATM-detail-only messages
- Unknown debit/credit types

### Database Schema
```sql
CREATE TABLE transactions(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  sender TEXT NOT NULL,
  message TEXT NOT NULL,
  amount REAL NOT NULL,
  type TEXT NOT NULL,        -- 'credit' or 'debit'
  date TEXT NOT NULL,        -- ISO 8601 format
  bank TEXT NOT NULL,        -- Bank name
  label TEXT                 -- User-assigned category
);

-- Performance & dedup indexes
CREATE INDEX idx_transactions_date ON transactions(date DESC);
CREATE INDEX idx_transactions_type ON transactions(type);
CREATE INDEX idx_transactions_bank ON transactions(bank);
CREATE UNIQUE INDEX idx_transactions_dedup ON transactions(sender, message);
```

## 🔒 Permissions

The app requires the following Android permissions:

```xml
<uses-permission android:name="android.permission.READ_SMS"/>
<uses-permission android:name="android.permission.RECEIVE_SMS"/>
```

These permissions are:
- ✅ **Required**: For reading SMS messages
- ✅ **Secure**: Data stays on your device
- ✅ **Transparent**: Only bank SMS are processed

## 📈 Performance Optimizations

### SMS Reading
- **Date Filtering**: Optional look-back window (7/90/180 days or full history)
- **Sender Filtering**: Pre-filters messages by bank keywords
- **Batch Processing**: Efficient parsing of multiple messages

### Database Operations
- **Batch Inserts**: Multiple transactions inserted together
- **Indexed Queries**: Fast date range, type, bank, and label filtering
- **Dedup Index**: `(sender, message)` unique index prevents duplicate imports

### UI Performance
- **Efficient Lists**: Virtual scrolling for large datasets
- **Lazy Loading**: Data loaded asynchronously with progress feedback
- **Optimized Builds**: Tree-shaking and minification

## 🐛 Troubleshooting

### Common Issues

**SMS Permission Not Working**
```bash
# Check if permissions are granted in Android settings
# App Settings > Permissions > SMS
```

**App Not Reading SMS**
- Ensure SMS permission is granted
- Try restarting the app
- Check if the SMS contains bank transaction keywords
- If permission was denied permanently, use **Settings → Sync Now** to open the system settings

**Duplicate Transactions**
- Re-syncing is safe: the unique `(sender, message)` index prevents duplicates

**Slow Performance**
- Clear app data (Settings → Clear All Data) to reset the database
- Restart device if needed
- Check available storage space

### Debug Mode
```bash
flutter run --debug
```

### Release Build
```bash
flutter build apk --release --no-shrink
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🙋 Support

For support and questions:
- Create an issue on GitHub
- Check the troubleshooting section
- Review the code for implementation details

---

**Made with ❤️ using Flutter**
