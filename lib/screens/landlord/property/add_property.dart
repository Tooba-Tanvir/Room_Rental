// landlord/property/add property
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

// =====================
// Location Picker Screen
// =====================
class LocationPickerScreen extends StatefulWidget {
  final LatLng? initialLocation;
  const LocationPickerScreen({Key? key, this.initialLocation}) : super(key: key);

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  LatLng? _selectedLocation;
  final MapController _mapController = MapController();
  final LatLng _initialCenter = const LatLng(33.6844, 73.0479);

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;
  }

  void _onMapTap(TapPosition tapPosition, LatLng latLng) {
    setState(() => _selectedLocation = latLng);
  }

  void _confirmLocation() {
    if (_selectedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please tap on the map to select a location'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    Navigator.pop(context, _selectedLocation);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick Location', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLocation ?? _initialCenter,
              initialZoom: 13,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.yourapp.name',
              ),
              if (_selectedLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selectedLocation!,
                      width: 60,
                      height: 60,
                      child: const Icon(Icons.location_pin, color: Colors.deepPurple, size: 48),
                    ),
                  ],
                ),
            ],
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8)],
              ),
              child: Row(
                children: [
                  const Icon(Icons.touch_app_outlined, color: Colors.deepPurple, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _selectedLocation == null
                          ? 'Tap anywhere on the map to pin your location'
                          : 'Tap again to move the pin',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_selectedLocation != null)
            Positioned(
              bottom: 100,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8)],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.location_on, color: Colors.deepPurple, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Selected Location', style: TextStyle(fontSize: 11, color: Colors.grey)),
                          Text(
                            'Lat: ${_selectedLocation!.latitude.toStringAsFixed(5)}, '
                            'Lng: ${_selectedLocation!.longitude.toStringAsFixed(5)}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _selectedLocation = null),
                      child: const Icon(Icons.close, color: Colors.grey, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
            child: ElevatedButton.icon(
              onPressed: _confirmLocation,
              icon: const Icon(Icons.check_circle_outline, color: Colors.white),
              label: const Text('Confirm Location',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: _selectedLocation != null ? Colors.deepPurple : Colors.grey,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================
// Add Property Screen
// =====================
class AddPropertyScreen extends StatefulWidget {
  const AddPropertyScreen({Key? key}) : super(key: key);

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;
  bool _isSaving = false;

  // ✅ FIX: starts at 0, and the stepper has 3 steps (indices 0, 1, 2)
  int _currentStep = 0;

  // ---- Controllers ----
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _rulesController = TextEditingController();
  final TextEditingController _roomsController = TextEditingController();
  final TextEditingController _bathroomsController = TextEditingController();
  final TextEditingController _floorController = TextEditingController();
  final TextEditingController _areaController = TextEditingController();

  // ---- Location ----
  LatLng? _pickedLatLng;

  // ---- Dropdowns ----
  String _selectedType = 'Room';
  String _selectedGender = 'Any';
  String _selectedTenantType = 'Any';
  String _selectedFurnishing = 'Unfurnished';
  DateTime? _availableFrom;

  final List<String> _propertyTypes = ['Room', 'Apartment'];
  final List<String> _genderOptions = ['Any', 'Male Only', 'Female Only'];
  final List<String> _tenantTypes = ['Any', 'Students Only', 'Professionals Only'];
  final List<String> _furnishingOptions = ['Unfurnished', 'Semi-Furnished', 'Fully Furnished'];

  // ---- Facilities ----
  final Map<String, bool> _facilities = {
    'WiFi': false, 'AC': false, 'Parking': false, 'Laundry': false,
    'Generator': false, 'Water 24/7': false, 'Security Guard': false,
    'CCTV': false, 'Lift': false, 'Gas': false,
  };

  // ---- Lifestyle ----
  final Map<String, bool> _lifestyle = {
    'No Smoking': false, 'No Pets': false, 'No Parties': false,
    'Quiet Hours': false, 'Couples Allowed': false, 'Visitors Allowed': false,
  };

  // ✅ Total steps = 3, so last index = 2
  static const int _totalSteps = 3;
  static const int _lastStepIndex = _totalSteps - 1; // = 2

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    _rulesController.dispose();
    _roomsController.dispose();
    _bathroomsController.dispose();
    _floorController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  Future<void> _openLocationPicker() async {
    final LatLng? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(initialLocation: _pickedLatLng),
      ),
    );
    if (result != null) {
      setState(() {
        _pickedLatLng = result;
        _locationController.text =
            '${result.latitude.toStringAsFixed(5)}, ${result.longitude.toStringAsFixed(5)}';
      });
    }
  }

  void _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: Colors.deepPurple),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _availableFrom = picked);
  }

  void _submitProperty() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _currentStep = 0);
      return;
    }
    if (_pickedLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please pick a location on the map'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _currentStep = 0);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final selectedFacilities =
          _facilities.entries.where((e) => e.value).map((e) => e.key).toList();
      final selectedLifestyle =
          _lifestyle.entries.where((e) => e.value).map((e) => e.key).toList();

      await FirebaseFirestore.instance.collection('properties').add({
        'landlordId': landlordId,
        'title': _titleController.text.trim(),
        'description': _descController.text.trim(),
        'price': _priceController.text.trim(),
        'location': _locationController.text.trim(),
        'latitude': _pickedLatLng!.latitude,
        'longitude': _pickedLatLng!.longitude,
        'geoPoint': GeoPoint(_pickedLatLng!.latitude, _pickedLatLng!.longitude),
        'type': _selectedType,
        'rooms': _roomsController.text.trim(),
        'bathrooms': _bathroomsController.text.trim(),
        'floor': _floorController.text.trim(),
        'area': _areaController.text.trim(),
        'furnishing': _selectedFurnishing,
        'genderPreference': _selectedGender,
        'tenantType': _selectedTenantType,
        'facilities': selectedFacilities,
        'lifestyle': selectedLifestyle,
        'rules': _rulesController.text.trim(),
        'availableFrom':
            _availableFrom != null ? Timestamp.fromDate(_availableFrom!) : null,
        'status': 'Available',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      setState(() => _isSaving = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Property listed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } on FirebaseException catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        _showErrorDialog(
          title: 'Firestore Save Failed',
          message:
              'Code: ${e.code}\nMessage: ${e.message}\n\n'
              'Firestore rules check karo — "allow write: if request.auth != null;"',
        );
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        _showErrorDialog(title: 'Unexpected Error', message: e.toString());
      }
    }
  }

  void _showErrorDialog({required String title, required String message}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(message, style: const TextStyle(fontSize: 13)),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Add New Property', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: Stepper(
          currentStep: _currentStep,
          onStepTapped: (step) => setState(() => _currentStep = step),
          onStepContinue: () {
            // ✅ FIX: was (_currentStep < 3) which allowed index 3 with only 3 steps
            // Now correctly checks against _lastStepIndex (= 2)
            if (_currentStep < _lastStepIndex) {
              setState(() => _currentStep++);
            } else {
              _submitProperty();
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) {
              setState(() => _currentStep--);
            } else {
              Navigator.pop(context);
            }
          },
          controlsBuilder: (context, details) {
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : details.onStepContinue,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: _isSaving && _currentStep == _lastStepIndex
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : Text(
                              _currentStep == _lastStepIndex ? 'Submit Property' : 'Continue',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: details.onStepCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.deepPurple,
                        side: const BorderSide(color: Colors.deepPurple),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(_currentStep == 0 ? 'Cancel' : 'Back'),
                    ),
                  ),
                ],
              ),
            );
          },
          steps: [
            // =====================
            // Step 1: Basic Info  (index 0)
            // =====================
            Step(
              title: const Text('Basic Info'),
              isActive: _currentStep >= 0,
              state: _currentStep > 0 ? StepState.complete : StepState.indexed,
              content: Column(
                children: [
                  _FieldLabel(label: 'Property Title'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _titleController,
                    decoration: _inputDecoration(hint: 'e.g. Cozy Room in F-7', icon: Icons.home_outlined),
                    validator: (val) => val == null || val.isEmpty ? 'Title is required' : null,
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Property Type'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedType,
                    decoration: _inputDecoration(hint: 'Select type', icon: Icons.category_outlined),
                    items: _propertyTypes
                        .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedType = val!),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Description'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _descController,
                    maxLines: 4,
                    decoration: _inputDecoration(
                        hint: 'Describe your property...', icon: Icons.description_outlined),
                    validator: (val) => val == null || val.isEmpty ? 'Description is required' : null,
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Monthly Rent (Rs.)'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration:
                        _inputDecoration(hint: 'e.g. 15000', icon: Icons.attach_money_outlined),
                    validator: (val) => val == null || val.isEmpty ? 'Price is required' : null,
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Location'),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _locationController,
                          readOnly: true,
                          decoration: _inputDecoration(
                            hint: 'Tap map icon to pick location',
                            icon: Icons.location_on_outlined,
                          ),
                          validator: (val) =>
                              val == null || val.isEmpty ? 'Location is required' : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _openLocationPicker,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.map_outlined, color: Colors.white, size: 22),
                        ),
                      ),
                    ],
                  ),
                  if (_pickedLatLng != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      height: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.deepPurple.shade200),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          children: [
                            FlutterMap(
                              options: MapOptions(
                                initialCenter: _pickedLatLng!,
                                initialZoom: 14,
                                interactionOptions: const InteractionOptions(
                                  flags: InteractiveFlag.none,
                                ),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.yourapp.name',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: _pickedLatLng!,
                                      width: 40,
                                      height: 40,
                                      child: const Icon(Icons.location_pin,
                                          color: Colors.deepPurple, size: 36),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: GestureDetector(
                                onTap: _openLocationPicker,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.deepPurple,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.edit_location_alt, color: Colors.white, size: 14),
                                      SizedBox(width: 4),
                                      Text('Change',
                                          style: TextStyle(color: Colors.white, fontSize: 11)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Available From'),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_outlined,
                              color: Colors.deepPurple, size: 20),
                          const SizedBox(width: 12),
                          Text(
                            _availableFrom != null
                                ? '${_availableFrom!.day}/${_availableFrom!.month}/${_availableFrom!.year}'
                                : 'Select available date',
                            style: TextStyle(
                              color: _availableFrom != null ? Colors.black87 : Colors.grey,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // =====================
            // Step 2: Details  (index 1)
            // =====================
            Step(
              title: const Text('Details'),
              isActive: _currentStep >= 1,
              state: _currentStep > 1 ? StepState.complete : StepState.indexed,
              content: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel(label: 'Rooms'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _roomsController,
                              keyboardType: TextInputType.number,
                              decoration: _inputDecoration(hint: '1', icon: Icons.bed_outlined),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel(label: 'Bathrooms'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _bathroomsController,
                              keyboardType: TextInputType.number,
                              decoration:
                                  _inputDecoration(hint: '1', icon: Icons.bathtub_outlined),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel(label: 'Floor'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _floorController,
                              keyboardType: TextInputType.number,
                              decoration:
                                  _inputDecoration(hint: 'e.g. 2', icon: Icons.layers_outlined),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _FieldLabel(label: 'Area (sq ft)'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _areaController,
                              keyboardType: TextInputType.number,
                              decoration: _inputDecoration(
                                  hint: 'e.g. 500', icon: Icons.square_foot_outlined),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Furnishing'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedFurnishing,
                    decoration:
                        _inputDecoration(hint: 'Select furnishing', icon: Icons.chair_outlined),
                    items: _furnishingOptions
                        .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedFurnishing = val!),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Gender Preference'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedGender,
                    decoration: _inputDecoration(
                        hint: 'Select gender preference', icon: Icons.people_outline),
                    items: _genderOptions
                        .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedGender = val!),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Preferred Tenant'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedTenantType,
                    decoration: _inputDecoration(
                        hint: 'Select tenant type', icon: Icons.person_outline),
                    items: _tenantTypes
                        .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedTenantType = val!),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Facilities'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _facilities.keys.map((key) {
                      final isSelected = _facilities[key]!;
                      return GestureDetector(
                        onTap: () => setState(() => _facilities[key] = !_facilities[key]!),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.deepPurple : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: isSelected ? Colors.deepPurple : Colors.grey.shade300),
                          ),
                          child: Text(
                            key,
                            style: TextStyle(
                              fontSize: 13,
                              color: isSelected ? Colors.white : Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Lifestyle Preferences'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _lifestyle.keys.map((key) {
                      final isSelected = _lifestyle[key]!;
                      return GestureDetector(
                        onTap: () => setState(() => _lifestyle[key] = !_lifestyle[key]!),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.teal : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: isSelected ? Colors.teal : Colors.grey.shade300),
                          ),
                          child: Text(
                            key,
                            style: TextStyle(
                              fontSize: 13,
                              color: isSelected ? Colors.white : Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'House Rules'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _rulesController,
                    maxLines: 3,
                    decoration: _inputDecoration(
                      hint: 'e.g. No overnight guests, Quiet after 10pm...',
                      icon: Icons.rule_outlined,
                    ),
                  ),
                ],
              ),
            ),

            // =====================
            // Step 3: Review & Submit  (index 2)  ✅ This is now correctly the LAST step
            // =====================
            Step(
              title: const Text('Review & Submit'),
              isActive: _currentStep >= 2,
              state: StepState.indexed,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ReviewRow(label: 'Title', value: _titleController.text),
                  _ReviewRow(label: 'Type', value: _selectedType),
                  _ReviewRow(label: 'Price', value: 'Rs. ${_priceController.text} / month'),
                  _ReviewRow(label: 'Location', value: _locationController.text),
                  if (_pickedLatLng != null)
                    _ReviewRow(
                      label: 'Coordinates',
                      value:
                          '${_pickedLatLng!.latitude.toStringAsFixed(4)}, ${_pickedLatLng!.longitude.toStringAsFixed(4)}',
                    ),
                  _ReviewRow(label: 'Rooms', value: _roomsController.text),
                  _ReviewRow(label: 'Bathrooms', value: _bathroomsController.text),
                  _ReviewRow(label: 'Furnishing', value: _selectedFurnishing),
                  _ReviewRow(label: 'Gender Pref.', value: _selectedGender),
                  _ReviewRow(label: 'Tenant Type', value: _selectedTenantType),
                  _ReviewRow(
                    label: 'Facilities',
                    value: _facilities.entries
                        .where((e) => e.value)
                        .map((e) => e.key)
                        .join(', '),
                  ),
                  _ReviewRow(
                    label: 'Lifestyle',
                    value: _lifestyle.entries
                        .where((e) => e.value)
                        .map((e) => e.key)
                        .join(', '),
                  ),
                  _ReviewRow(
                    label: 'Available From',
                    value: _availableFrom != null
                        ? '${_availableFrom!.day}/${_availableFrom!.month}/${_availableFrom!.year}'
                        : 'Not set',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.deepPurple),
      filled: true,
      fillColor: Colors.grey.shade100,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.red)),
    );
  }
}

// =====================
// Field Label
// =====================
class _FieldLabel extends StatelessWidget {
  final String label;
  const _FieldLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey),
      ),
    );
  }
}

// =====================
// Review Row
// =====================
class _ReviewRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReviewRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600)),
          ),
          Expanded(
            child: Text(value.isEmpty ? 'Not set' : value,
                style: const TextStyle(fontSize: 13, color: Colors.black87)),
          ),
        ],
      ),
    );
  }
}