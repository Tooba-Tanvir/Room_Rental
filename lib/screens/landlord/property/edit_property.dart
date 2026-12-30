//landlord/property/edit property
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:io';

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

          // Instruction Banner
          Positioned(
            top: 16, left: 16, right: 16,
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

          // Coordinates Card
          if (_selectedLocation != null)
            Positioned(
              bottom: 100, left: 16, right: 16,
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

          // Confirm Button
          Positioned(
            bottom: 24, left: 16, right: 16,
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
// Edit Property Screen
// =====================
class EditPropertyScreen extends StatefulWidget {
  final String propertyId;
  final Map<String, dynamic> propertyData;

  const EditPropertyScreen({
    Key? key,
    required this.propertyId,
    required this.propertyData,
  }) : super(key: key);

  @override
  State<EditPropertyScreen> createState() => _EditPropertyScreenState();
}

class _EditPropertyScreenState extends State<EditPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;
  bool _isSaving = false;
  int _currentStep = 0;

  // ---- Controllers ----
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _priceController;
  late TextEditingController _locationController;
  late TextEditingController _rulesController;
  late TextEditingController _roomsController;
  late TextEditingController _bathroomsController;
  late TextEditingController _floorController;
  late TextEditingController _areaController;

  // ---- Location ----
  LatLng? _pickedLatLng;

  // ---- Dropdowns ----
  late String _selectedType;
  late String _selectedGender;
  late String _selectedTenantType;
  late String _selectedFurnishing;
  late String _selectedStatus;
  DateTime? _availableFrom;

  final List<String> _propertyTypes = ['Room', 'Apartment', 'House', 'Hostel', 'Studio'];
  final List<String> _genderOptions = ['Any', 'Male Only', 'Female Only'];
  final List<String> _tenantTypes = ['Any', 'Students Only', 'Professionals Only', 'Family Only'];
  final List<String> _furnishingOptions = ['Unfurnished', 'Semi-Furnished', 'Fully Furnished'];
  final List<String> _statusOptions = ['Available', 'Rented', 'Under Review'];

  // ---- Facilities ----
  late Map<String, bool> _facilities;

  // ---- Lifestyle ----
  late Map<String, bool> _lifestyle;

 
  @override
  void initState() {
    super.initState();
    _initializeFields();
  }

  void _initializeFields() {
    final data = widget.propertyData;

    _titleController = TextEditingController(text: data['title'] ?? '');
    _descController = TextEditingController(text: data['description'] ?? '');
    _priceController = TextEditingController(text: data['price'] ?? '');
    _locationController = TextEditingController(text: data['location'] ?? '');
    _rulesController = TextEditingController(text: data['rules'] ?? '');
    _roomsController = TextEditingController(text: data['rooms'] ?? '');
    _bathroomsController = TextEditingController(text: data['bathrooms'] ?? '');
    _floorController = TextEditingController(text: data['floor'] ?? '');
    _areaController = TextEditingController(text: data['area'] ?? '');

    _selectedType = data['type'] ?? 'Room';
    _selectedGender = data['genderPreference'] ?? 'Any';
    _selectedTenantType = data['tenantType'] ?? 'Any';
    _selectedFurnishing = data['furnishing'] ?? 'Unfurnished';
    _selectedStatus = data['status'] ?? 'Available';

    // Load existing lat/lng from Firestore if available
    if (data['latitude'] != null && data['longitude'] != null) {
      _pickedLatLng = LatLng(
        (data['latitude'] as num).toDouble(),
        (data['longitude'] as num).toDouble(),
      );
    }

    if (data['availableFrom'] != null) {
      _availableFrom = (data['availableFrom'] as Timestamp).toDate();
    }


    final existingFacilities = List<String>.from(data['facilities'] ?? []);
    _facilities = {
      'WiFi': existingFacilities.contains('WiFi'),
      'AC': existingFacilities.contains('AC'),
      'Parking': existingFacilities.contains('Parking'),
      'Laundry': existingFacilities.contains('Laundry'),
      'Generator': existingFacilities.contains('Generator'),
      'Water 24/7': existingFacilities.contains('Water 24/7'),
      'Security Guard': existingFacilities.contains('Security Guard'),
      'CCTV': existingFacilities.contains('CCTV'),
      'Lift': existingFacilities.contains('Lift'),
      'Gas': existingFacilities.contains('Gas'),
    };

    final existingLifestyle = List<String>.from(data['lifestyle'] ?? []);
    _lifestyle = {
      'No Smoking': existingLifestyle.contains('No Smoking'),
      'No Pets': existingLifestyle.contains('No Pets'),
      'No Parties': existingLifestyle.contains('No Parties'),
      'Quiet Hours': existingLifestyle.contains('Quiet Hours'),
      'Couples Allowed': existingLifestyle.contains('Couples Allowed'),
      'Visitors Allowed': existingLifestyle.contains('Visitors Allowed'),
    };
  }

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

  // ---- Open Map Picker ----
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
      initialDate: _availableFrom ?? DateTime.now(),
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

  void _updateProperty() async {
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
      final selectedFacilities = _facilities.entries.where((e) => e.value).map((e) => e.key).toList();
      final selectedLifestyle = _lifestyle.entries.where((e) => e.value).map((e) => e.key).toList();

      await FirebaseFirestore.instance
          .collection('properties')
          .doc(widget.propertyId)
          .update({
        'title': _titleController.text.trim(),
        'description': _descController.text.trim(),
        'price': _priceController.text.trim(),
        'location': _locationController.text.trim(),
        // ---- Updated lat/lng ----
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
        'status': _selectedStatus,
        'availableFrom': _availableFrom != null ? Timestamp.fromDate(_availableFrom!) : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Property updated successfully'), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } catch (e) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
      );
    }
  }

  void _showDeleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Property'),
        content: const Text('Are you sure you want to delete this property? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseFirestore.instance
                  .collection('properties')
                  .doc(widget.propertyId)
                  .delete();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Property deleted successfully'), backgroundColor: Colors.red),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete'),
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
        title: const Text('Edit Property', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _showDeleteDialog,
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete Property',
          ),
          TextButton(
            onPressed: _isSaving ? null : _updateProperty,
            child: _isSaving
                ? const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Stepper(
          currentStep: _currentStep,
          onStepTapped: (step) => setState(() => _currentStep = step),
          onStepContinue: () {
            if (_currentStep < 3) {
              setState(() => _currentStep++);
            } else {
              _updateProperty();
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
                      child: _isSaving && _currentStep == 3
                          ? const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : Text(
                              _currentStep == 3 ? 'Update Property' : 'Continue',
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
            // Step 1: Basic Info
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
                    items: _propertyTypes.map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(),
                    onChanged: (val) => setState(() => _selectedType = val!),
                  ),

                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Property Status'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedStatus,
                    decoration: _inputDecoration(hint: 'Select status', icon: Icons.info_outline),
                    items: _statusOptions.map((status) => DropdownMenuItem(value: status, child: Text(status))).toList(),
                    onChanged: (val) => setState(() => _selectedStatus = val!),
                  ),

                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Description'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _descController,
                    maxLines: 4,
                    decoration: _inputDecoration(hint: 'Describe your property...', icon: Icons.description_outlined),
                    validator: (val) => val == null || val.isEmpty ? 'Description is required' : null,
                  ),

                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Monthly Rent (Rs.)'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration(hint: 'e.g. 15000', icon: Icons.attach_money_outlined),
                    validator: (val) => val == null || val.isEmpty ? 'Price is required' : null,
                  ),

                  const SizedBox(height: 14),

                  // ---- LOCATION WITH MAP PICKER ----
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
                          validator: (val) => val == null || val.isEmpty ? 'Location is required' : null,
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

                  // Mini Map Preview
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
                                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.yourapp.name',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: _pickedLatLng!,
                                      width: 40,
                                      height: 40,
                                      child: const Icon(Icons.location_pin, color: Colors.deepPurple, size: 36),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Positioned(
                              top: 6, right: 6,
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
                                      Text('Change', style: TextStyle(color: Colors.white, fontSize: 11)),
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
                          const Icon(Icons.calendar_today_outlined, color: Colors.deepPurple, size: 20),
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
                          const Spacer(),
                          const Icon(Icons.edit_calendar_outlined, color: Colors.deepPurple, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // =====================
            // Step 2: Details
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
                              decoration: _inputDecoration(hint: '1', icon: Icons.bathtub_outlined),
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
                              decoration: _inputDecoration(hint: 'e.g. 2', icon: Icons.layers_outlined),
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
                              decoration: _inputDecoration(hint: 'e.g. 500', icon: Icons.square_foot_outlined),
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
                    decoration: _inputDecoration(hint: 'Select furnishing', icon: Icons.chair_outlined),
                    items: _furnishingOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                    onChanged: (val) => setState(() => _selectedFurnishing = val!),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Gender Preference'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedGender,
                    decoration: _inputDecoration(hint: 'Select gender preference', icon: Icons.people_outline),
                    items: _genderOptions.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
                    onChanged: (val) => setState(() => _selectedGender = val!),
                  ),
                  const SizedBox(height: 14),
                  _FieldLabel(label: 'Preferred Tenant'),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _selectedTenantType,
                    decoration: _inputDecoration(hint: 'Select tenant type', icon: Icons.person_outline),
                    items: _tenantTypes.map((opt) => DropdownMenuItem(value: opt, child: Text(opt))).toList(),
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
                            border: Border.all(color: isSelected ? Colors.deepPurple : Colors.grey.shade300),
                          ),
                          child: Text(key,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: isSelected ? Colors.white : Colors.grey.shade700,
                                  fontWeight: FontWeight.w500)),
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
                            border: Border.all(color: isSelected ? Colors.teal : Colors.grey.shade300),
                          ),
                          child: Text(key,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: isSelected ? Colors.white : Colors.grey.shade700,
                                  fontWeight: FontWeight.w500)),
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
                    decoration: _inputDecoration(hint: 'e.g. No overnight guests...', icon: Icons.rule_outlined),
                  ),
                ],
              ),
            ),
            // =====================
            // Step 4: Review
            // =====================
            Step(
              title: const Text('Review & Update'),
              isActive: _currentStep >= 3,
              state: StepState.indexed,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ReviewRow(label: 'Title', value: _titleController.text),
                  _ReviewRow(label: 'Type', value: _selectedType),
                  _ReviewRow(label: 'Status', value: _selectedStatus),
                  _ReviewRow(label: 'Price', value: 'Rs. ${_priceController.text} / month'),
                  _ReviewRow(label: 'Location', value: _locationController.text),
                  if (_pickedLatLng != null)
                    _ReviewRow(
                      label: 'Coordinates',
                      value: '${_pickedLatLng!.latitude.toStringAsFixed(4)}, ${_pickedLatLng!.longitude.toStringAsFixed(4)}',
                    ),
                  _ReviewRow(label: 'Rooms', value: _roomsController.text),
                  _ReviewRow(label: 'Bathrooms', value: _bathroomsController.text),
                  _ReviewRow(label: 'Furnishing', value: _selectedFurnishing),
                  _ReviewRow(label: 'Gender Pref.', value: _selectedGender),
                  _ReviewRow(label: 'Tenant Type', value: _selectedTenantType),
                  _ReviewRow(
                    label: 'Facilities',
                    value: _facilities.entries.where((e) => e.value).map((e) => e.key).join(', '),
                  ),
                  _ReviewRow(
                    label: 'Lifestyle',
                    value: _lifestyle.entries.where((e) => e.value).map((e) => e.key).join(', '),
                  ),
                  _ReviewRow(
                    label: 'Available From',
                    value: _availableFrom != null
                        ? '${_availableFrom!.day}/${_availableFrom!.month}/${_availableFrom!.year}'
                        : 'Not set',
                  ),
                 
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _showDeleteDialog,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete This Property'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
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
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.red)),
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
      child: Text(label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey)),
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
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade600)),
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