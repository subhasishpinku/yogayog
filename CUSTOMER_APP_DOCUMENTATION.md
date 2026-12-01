# Yogayog Customer App — পূর্ণ Functional Documentation

এই ডকুমেন্টটি `lib/`-এর বর্তমান Flutter source code দেখে তৈরি করা হয়েছে। এটি বর্তমান implementation-এর as-is documentation; backend-এর আলাদা API specification না থাকায় যেখানে payload পুরোপুরি নির্দিষ্ট নয়, সেখানে screen/service code-এ দেখা field-গুলো দেওয়া হয়েছে।

## 1. অ্যাপের উদ্দেশ্য

Yogayog customer app হলো courier/logistics booking platform। Customer মোবাইল OTP দিয়ে login/registration করে বিভিন্ন ধরনের delivery/courier service বুক করতে পারে, rate দেখতে পারে, wallet বা BillDesk দিয়ে payment করতে পারে, shipment track করতে পারে এবং invoice, KYC, claim/refund ও support ব্যবহার করতে পারে।

## 2. High-level application flow

```text
Splash
  ├─ saved auth token থাকলে Dashboard
  └─ token না থাকলে Login

Login → Mobile OTP → নতুন user হলে Registration → Email OTP → Dashboard

Dashboard → Service নির্বাচন
  ├─ Local Bike / Local Truck
  ├─ National (domestic)
  ├─ National Import / Export
  └─ International Import / Export

Service flow → Pickup/Drop → Package → PIN/serviceability → Rate → Courier/vehicle
             → Confirm order → Wallet/BillDesk payment → Booking success → Tracking
```

## 3. Application-level logic

### Startup and global guards

- `main.dart` শুরুতে `SharedPreferences` থেকে `auth_token` load করে এবং Bearer token হিসেবে Dio header-এ বসায়।
- Notification permission চাওয়া হয় এবং local notification plugin initialize করা হয়।
- `MultiProvider` দিয়ে সব screen-এর state/service provider register করা হয়েছে।
- `NetworkProvider` internet না থাকলে পুরো child-এর বদলে `NoInternetScreen` দেখায়।
- `LocationServiceProvider` GPS বন্ধ থাকলে `GpsOffScreen` দেখায়।
- API base URL: `https://courier.yogayog.net/api/`। Timeout connect/receive উভয়ই 20 seconds।
- API response সাধারণত `success == true` হলে valid ধরা হয়; error হলে response message বা network error UI-তে দেখানো হয়।

### Authentication

1. Login screen-এ 10-digit mobile number নেওয়া হয়।
2. `auth/send-otp`-এ `login_as` এবং `mobile` পাঠানো হয়।
3. OTP screen-এ OTP verify হয়: `auth/verify-otp`।
4. নতুন account হলে registration screen খোলে; existing user হলে Dashboard।
5. Registration-এর আগে email OTP verify বাধ্যতামূলক এবং terms accept করতে হয়।
6. সফল registration/login response-এর token SharedPreferences-এ রাখা হয় এবং Dashboard খোলে।
7. Logout confirmation-এর পর `logout` endpoint call করে local auth state clear করার intended flow আছে।

### Registration fields and rules

| Field | API key | Rule/ব্যবহার |
|---|---|---|
| Name | `name` | Required |
| Email | `email` | Required; email OTP পাঠানো হয় |
| Mobile | `mobile` | Login screen থেকে আসে |
| Account type | `client_type` | UI selection; lowercase পাঠানো হয় |
| Payment mode | `payment_mode` | UI selection; lowercase পাঠানো হয় |
| Markup type | `markup_type` | Service method-এ আছে; UI flow-এ আলাদা visible input সব জায়গায় নেই—backend contract verify করা দরকার |
| Address | `address` | Required |
| City | `city` | Pincode lookup থেকে auto-fill হতে পারে |
| State | `state` | Pincode lookup থেকে auto-fill হতে পারে |
| Pincode | `pincode` | 6-digit India PIN lookup |
| Terms accepted | — | API-তে নয়; client-side gate |

### Dashboard and home

- Profile load: `profile`। Stored profile fields: name, email, mobile, payment mode, account type, address, city, PIN, state।
- Dynamic service cards: `static-services` থেকে `service_id`, `name`, `description`, `icon`, `price`।
- Middle banners: `home-screen-middle-banners`; image URL-এর একাধিক backend key support করা হয়েছে।
- Quick tracking: `tracking_number` দিয়ে `track-order` POST call।
- Tracking result fields: order ID, customer name, weight, value, status, last updated, timeline।
- More/menu area থেকে profile, wallet, history, invoices, saved address, nearest hub/branch, contacts, cutoff time, terms/privacy, help/support, claims/refund ইত্যাদি খোলা যায়।

## 4. Booking modules

### Common booking data

প্রায় সব booking flow-তে নিচের দুইটি location object থাকে:

**Pickup**

- `name`, `mobile`
- `address`/`street`
- `house_no`/`house_number`/`house_numb`
- `city`, `state`, `country`
- `pincode`/`pin`
- `lat`, `lng` বা `lon`

**Drop/Delivery**

- একই location fields: name, phone/mobile, address, house number, city, state, country, PIN, latitude, longitude

**Package**

- Package type/category
- Package description/instruction
- Number of packages/quantity
- Weight বা approximate weight
- Dimension: length, breadth, height (cm)
- Shipment value যেখানে প্রয়োজন

### Local Bike

Screen/module: `bikescreen/`

1. Pickup/drop address search বা saved address থেকে select।
2. Pickup এবং drop PIN serviceability check।
3. `locations/pickup` বা `locations/drop` দিয়ে address save করা যায়।
4. Rate request-এর required fields:

```json
{
  "service_id": 0,
  "sub_service_id": 0,
  "package_type_id": 0,
  "weight": 0.0,
  "pickup_lat": 0.0,
  "pickup_lng": 0.0,
  "drop_lat": 0.0,
  "drop_lng": 0.0,
  "pickup_pincode": "000000",
  "delivery_pincode": "000000"
}
```

5. Rate response-এ service type, distance এবং vehicle-wise rate আসে।
6. Vehicle rate fields: `vehicle_type`, `base_price`, `price`, এবং breakdown: base price, other charges, markup, GST, CGST, SGST, discount, final price।
7. Confirm screen-এ drop name, drop phone এবং drop house number missing থাকলে order/payment আটকে যায়।
8. Payment success হলে booking success screen এবং invoice download option থাকে।

### Local Truck

Screen/module: `truckscreen/`

- Bike flow-এর মতো address, PIN, saved location, pickup/drop contact থাকে।
- Truck-specific vehicle selection screen আছে।
- Package dimensions ও weight বেশি গুরুত্ব পায়।
- Rate endpoint একই `rates`, তবে truck response model ব্যবহার করে।
- Truck confirm screen-এ delivery instruction/notes field আছে।

### National / domestic

Screen/module: `nationaldetails/`, `choosecourier/`, `confirmorder/`, `Payment/`

- Pickup এবং drop-এর PIN, house no, city/state, name/phone লাগে।
- Package dimensions: length, breadth, height (cm); weight/approximate weight; package type/quantity।
- Serviceability না থাকলে “This area is not serviceable” দেখানো হয়।
- Rate-এর পর courier নির্বাচন করা যায়।
- Domestic prepaid এবং postpaid order flow আছে; postpaid order endpoint `order/create-postpaid`।
- National import/export-এর জন্য আলাদা service, confirm ও payment screen আছে।

### International Import / Export

Screen/module: `internationalimport/`, `internationaldetails/`

- Pickup/drop location-এ country field অতিরিক্ত থাকে।
- Country, state, city, address, PIN, house no, contact name ও mobile নেওয়া হয়।
- Package dimensions, quantity এবং weight নেওয়া হয়।
- International courier নির্বাচন করা যায়।
- International rate এবং postpaid order flow `rates` ও `order/create-postpaid` দিয়ে চলে।
- Export tracking-এ map/route display-এর জন্য Google Directions API ব্যবহৃত হয়েছে।

## 5. Payment and order completion

Payment screens: `Payment/`

### Payment options

- Wallet payment: `customer-wallet-pay?amount=<amount>`।
- Online payment: প্রথমে `order/create`, তারপর `payment/create` দিয়ে BillDesk gateway initialization।
- Payment method select না করলে client-side error দেখায়।
- BillDesk response থেকে `orderId`, `mercid`, redirect `bdorderid`, authorization token parse করা হয়।
- Payment cancel হলে user-facing cancellation message দেখায়।

### Order result fields

- `order_id` বা `id`
- `invoice_id`
- `invoice_url`
- Numeric database ID invoice download-এর জন্য ব্যবহৃত হয়।

### Booking success

- Booking success screen-এ order/invoice summary।
- Invoice URL থাকলে direct download; না থাকলে `orders/{id}/invoice/download`।
- Home-এ ফেরার action আছে।

## 6. Tracking and shipment status

- Home quick tracking: AWB/order number input।
- Track-all-orders screen-এ search field: AWB, city বা receiver দিয়ে filter।
- Status-based tracking views আছে:
  - Local bike out for delivery
  - Local truck out for delivery
  - National in transit/out for delivery
  - International export
- Map route থাকলে Google Directions API থেকে polyline fetch করা হয়; না পেলে visual fallback route আঁকা হয়।
- Rider-এর নাম/মোবাইল থাকলে Call action এবং pickup/drop থাকলে Google Maps direction action থাকে।

## 7. History, shipment management and reschedule

### History

Endpoint: `bookings` (POST query parameters সহ)

Filter parameters: `service_id`, `sub_service_id`।

Booking fields:

- `id`, `order_id`, `order_no`, `service_id`, `sub_service_id`
- order date, service name, sub-service name
- amount, status, payment mode, payment done
- pickup city/name/address/mobile
- drop city/name/address/mobile
- rider name/mobile

Upcoming ও past order আলাদা tab/list। Status-এ “deliver” থাকলে delivered হিসেবে গণনা করা হয়।

### Order details/actions

- Order details modal/screen।
- Modify booking action।
- Reschedule pickup action।
- Cancel order confirmation UI আছে; cancellation API endpoint বর্তমান endpoint list-এ স্পষ্টভাবে নেই—backend integration verify করা দরকার।

### Reschedule

- Date নির্বাচন।
- Time slot: `18:30`, `19:00`, `19:30`, `20:00`।
- Review confirmation।
- POST fields: `order_id`, `pickup_date` (`YYYY-MM-DD`), `pickup_time`।

## 8. Wallet and ledger

- Add money screen থেকে amount input।
- Amount valid না হলে payment শুরু হয় না।
- Wallet payment gateway ব্যবহার করে balance add করা যায়।
- Wallet screen-এ current balance/summary এবং ledger action থাকে।
- Ledger endpoint: `customer-wallet-ledger`।
- Transaction model-এ সাধারণত amount, transaction type/status, date/reference/message জাতীয় backend fields display করার জন্য রাখা হয়।

## 9. KYC / paperwork

Screen: `paperworkrequired/`

### Supported documents

- PAN
- Aadhaar
- Voter ID

### KYC flow

1. `kyc/documents` দিয়ে document list/status load।
2. Document number input।
3. Verification endpoint:
   - PAN: `kyc/verify-pan`, field `pan`
   - Aadhaar: `kyc/verify-aadhar`, field `aadhaar`
   - Voter ID: `kyc/verify-voter`, field `voter_no`
4. Successful verification-এ `full_name` response পাওয়া যায়।
5. Image upload multipart form:
   - `document_type`
   - `number`
   - `file`

KYC document response fields: `type`, `label`, `number`, `uploaded`, `download_url`।

## 10. Shipment document upload

Screen: `shipmentdocument/`

- Existing order-এর জন্য document upload।
- Multipart fields: `order_id`, `document_type`, `file`।
- Document checklist UI ও Upload/Verify & Upload action আছে।
- Upload endpoint: `upload-document`।

## 11. Claims, disputes and refund

Screens: `disputes/`, `claimsrefund/`

### Claim submission fields

- `order_id`
- `issue` (selected issue type)
- `description`
- `photos[]` (এক বা একাধিক image)
- `video` (optional)

Submission multipart endpoint: `order/send-issue`।

### Claim list

- `order/get-issues` দিয়ে claim list load।
- Claim card-এ status/details এবং “View claim details”, “Contact support” জাতীয় action দেখানো হয়।

## 12. Address and location services

- Saved locations: `locations?service_id=<id>`।
- Pickup save: `locations/pickup`।
- Drop save: `locations/drop`।
- Saved address fields: id, name, mobile/phone, house number, address/street, city, PIN, state, country, latitude, longitude, flag।
- Google Places/Geocoding দিয়ে address suggestion ও PIN থেকে city/state auto-fill।
- PIN serviceability: `check/pincode-serviceability?pincode=<pin>`।
- Nearby branch/hub: `nearby-branches?city=<city>&state_code=<state>`।
- Branch/hub card-এ address, phone, airport/branch type ও direction action থাকতে পারে।

## 13. Support and information sections

- Help & Support: FAQ এবং contact option।
- Contact persons: `contacts`; group/category অনুযায়ী contact card, phone/action।
- Cut-off time: `cutoff-times` অথবা `cutoff-times/{serviceId}`।
- Terms & Privacy: `terms-and-conditions`; document/section/content structure।
- Invoices: `orders/invoices`; PDF list এবং download।
- Profile edit: name/email/mobile/address ধরনের profile information screen; কিছু verification action “available soon” placeholder হিসেবে আছে।

## 14. Complete endpoint inventory

| Method | Endpoint | ব্যবহারের উদ্দেশ্য |
|---|---|---|
| POST | `auth/send-otp` | Mobile OTP পাঠানো |
| POST | `auth/verify-otp` | Mobile OTP verify |
| POST | `auth/register-customer` | Customer account তৈরি |
| POST | `mail/send-otp` | Email OTP পাঠানো |
| POST | `mail/verify-otp` | Email OTP verify |
| POST | `logout` | Logout |
| GET | `profile` | Profile load |
| GET | `static-services` | Service catalogue |
| GET | `home-screen-middle-banners` | Home banners |
| POST | `track-order` | AWB/order tracking |
| GET | `customer-wallet-ledger` | Wallet ledger |
| POST | `customer-wallet-pay` | Wallet debit/add-money flow |
| POST | `bookings` | Booking history |
| GET | `locations` | Saved locations |
| POST | `locations/pickup` | Pickup address save |
| POST | `locations/drop` | Drop address save |
| POST | `rates` | Courier/vehicle rate calculation |
| POST | `order/create` | Prepaid order create |
| POST | `order/create-postpaid` | Postpaid order create |
| POST | `payment/create` | BillDesk payment initiate |
| GET | `nearby-branches` | Branch/hub list |
| GET | `cutoff-times` | All cutoff times |
| GET | `cutoff-times/{serviceId}` | Service cutoff time |
| GET | `contacts` | Contact persons |
| GET | `check/pincode-serviceability` | PIN serviceability |
| GET | `terms-and-conditions` | Terms/privacy |
| GET | `orders/invoices` | Invoice list |
| GET | `orders/{id}/invoice/download` | Invoice PDF download |
| GET | `kyc/documents` | KYC document status |
| POST | `kyc/verify-pan` | PAN verify |
| POST | `kyc/verify-aadhar` | Aadhaar verify |
| POST | `kyc/verify-voter` | Voter ID verify |
| POST | `kyc/documents` | KYC image upload |
| POST | `upload-document` | Shipment document upload |
| GET | `order/get-issues` | Claims list |
| POST | `order/send-issue` | Claim submit |
| POST | `order/reschedule-pickup` | Pickup reschedule |

## 15. State-management and project structure

- State management: `provider` + `ChangeNotifier`।
- Network/service layer: `lib/core/services/`।
- API constants: `lib/core/network/api_endpoints.dart`।
- HTTP client/auth token/cookies: `lib/core/network/api_client.dart`।
- Feature screens আলাদা folders-এ ভাগ করা: login, OTP, home, booking, payment, history, tracking, wallet, KYC, support ইত্যাদি।
- Payment gateway SDK project-এর `billDeskSDK/` folder-এ embedded package হিসেবে আছে।

## 16. বর্তমান implementation-এর গুরুত্বপূর্ণ gap / risk

এগুলো documentation-এর জন্য source review-এ পাওয়া engineering notes; এগুলো user-facing feature নয়।

1. `markup_type` registration service method-এ required হলেও registration screen থেকে সবসময় পাঠানো হচ্ছে না—API validation এলে registration fail করতে পারে।
2. কিছু screen/demo tracking data বা fallback UI ব্যবহার করে; production API response-এর সঙ্গে সব tracking screen fully wired কিনা আলাদা QA দরকার।
3. Google Maps/Places API key source code-এর default value হিসেবে আছে। Key rotate করে Android/iOS/web restriction এবং server-side proxy/secure configuration ব্যবহার করা উচিত।
4. API client request/response data `print` করে; release build-এ sensitive token, customer data, payment data logging বন্ধ করা উচিত।
5. `validateStatus` 500-এর নিচে সব status pass করে; প্রতিটি service-এ error handling ধারাবাহিক করা দরকার।
6. Order cancellation endpoint inventory-তে নেই, যদিও UI-তে cancellation confirmation আছে।
7. Profile edit screen-এ save/verification-এর কিছু অংশ placeholder বলে মনে হচ্ছে; backend update endpoint স্পষ্ট নেই।
8. Wallet debit, order creation এবং payment callback-এর idempotency/duplicate-submit protection backend ও UI—দুই দিকেই নিশ্চিত করা উচিত।
9. Logout-এর সময় token, cookie এবং cached profile data একসঙ্গে clear করা উচিত।
10. File upload-এ MIME type, size limit, image/video validation এবং upload progress UX যোগ করা দরকার।
11. Google API এবং BillDesk credential production secret হিসেবে source repository-তে রাখা যাবে না।

## 17. Recommended QA checklist

- New user: mobile OTP → email OTP → registration → dashboard
- Existing user: mobile OTP → dashboard
- Invalid/expired OTP, resend OTP, wrong email OTP
- No internet এবং GPS off অবস্থায় সব screen
- Saved pickup/drop address create এবং reuse
- Invalid PIN, serviceable PIN, non-serviceable PIN
- Bike/truck/national/international rate calculation
- Missing receiver name/phone/house number validation
- Wallet insufficient balance, successful wallet payment
- BillDesk success, cancel, timeout, retry এবং duplicate tap
- Booking success থেকে invoice download
- Upcoming/past history filter এবং order search
- Tracking: invalid AWB, active order, delivered order, route unavailable
- Reschedule date/time এবং API failure
- PAN/Aadhaar/Voter verify ও invalid document
- Shipment document upload এবং claim photo/video upload
- Logout-এর পর back navigation/token access বন্ধ

## 18. সংক্ষেপে customer-এর জন্য available sections

1. Login / OTP
2. New customer registration
3. Home/Dashboard
4. Book shipment
5. Local bike
6. Local truck
7. National courier
8. National import/export
9. International import/export
10. Choose courier/vehicle
11. Rate and order confirmation
12. Wallet and add money
13. BillDesk payment
14. Booking success and invoice
15. Track order / all orders
16. History / My shipments
17. Reschedule pickup
18. Saved addresses
19. Nearby hubs/branches
20. Contact persons
21. Cut-off time
22. KYC/paperwork
23. Shipment documents
24. Claims/disputes/refund
25. Invoices
26. Profile/edit profile
27. Help & support
28. Terms & privacy
29. Logout

