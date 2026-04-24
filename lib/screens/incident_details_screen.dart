import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/date_formatter.dart';
import '../widgets/advanced_dropdown.dart';
import '../widgets/confirmation_modal.dart';

class IncidentDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> incident;

  const IncidentDetailsScreen({super.key, required this.incident});

  @override
  State<IncidentDetailsScreen> createState() => _IncidentDetailsScreenState();
}

class _IncidentDetailsScreenState extends State<IncidentDetailsScreen> {
  late final SupabaseClient _supabase = Supabase.instance.client;
  late Map<String, dynamic> _incident;
  bool _isLoading = false;
  List<String> _statusOptions = [];
  List<String> _incidentTypeOptions = [];
  List<Map<String, dynamic>> _zones = [];

  // Field-specific editing
  bool _editingDescription = false;
  late TextEditingController _descriptionController;
  String? _selectedType;
  String? _selectedStatus;
  String? _selectedDistrictName;

  @override
  void initState() {
    super.initState();
    _incident = widget.incident;
    _descriptionController = TextEditingController(
      text: _incident['description'] ?? '',
    );
    _loadEnums();
    _loadZones();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadEnums() async {
    try {
      // Fetch enum values from PostgreSQL system tables
      final statusResponse = await _supabase.rpc(
        'get_enum_values',
        params: {'enum_name': 'incident_status_enum'},
      );

      final typeResponse = await _supabase.rpc(
        'get_enum_values',
        params: {'enum_name': 'incident_type_enum'},
      );

      setState(() {
        _statusOptions = (statusResponse as List)
            .map((e) => e['enum_value'] as String)
            .toList();
        _incidentTypeOptions = (typeResponse as List)
            .map((e) => e['enum_value'] as String)
            .toList();
      });
    } catch (e) {
      setState(() {
        _statusOptions = ['Reported', 'In Progress', 'Resolved', 'Cancelled'];
        _incidentTypeOptions = [
          'Accident',
          'Flooding',
          'Road Closure',
          'Construction',
          'Breakdown',
          'Stalled Vehicle',
        ];
      });
    }
  }

  Future<void> _loadZones() async {
    try {
      final response = await _supabase
          .from('zones')
          .select('zone_id, district_name')
          .order('district_name', ascending: true);

      setState(() {
        _zones = List<Map<String, dynamic>>.from(response);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading zones: $e')));
      }
    }
  }

  void _startEditingField(String fieldName) {
    if (_statusOptions.isEmpty || _incidentTypeOptions.isEmpty || _zones.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait for data to load before editing')),
      );
      return;
    }

    setState(() {
      // Initialize values based on field
      if (fieldName == 'type') {
        _selectedType = _incident['incident_type'] ?? _incidentTypeOptions.first;
      } else if (fieldName == 'district') {
        final zoneId = _incident['zone_id'] as int?;
        if (zoneId != null) {
          final zone = _zones.firstWhere(
            (z) => z['zone_id'] == zoneId,
            orElse: () => _zones.first,
          );
          _selectedDistrictName = zone['district_name'] as String;
        } else {
          _selectedDistrictName = _zones.first['district_name'] as String;
        }
      } else if (fieldName == 'description') {
        _editingDescription = true;
        _descriptionController.text = _incident['description'] ?? '';
      } else if (fieldName == 'status') {
        _selectedStatus = _incident['incident_status'] ?? _statusOptions.first;
      }
    });
  }

  void _cancelAllChanges() {
    setState(() {
      _selectedType = null;
      _selectedStatus = null;
      _selectedDistrictName = null;
      _editingDescription = false;
      _descriptionController.text = _incident['description'] ?? '';
    });
  }

  Future<void> _saveAllChanges() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final updateData = <String, dynamic>{};

      // Type
      if (_selectedType != null && _selectedType != _incident['incident_type']) {
        updateData['incident_type'] = _selectedType;
      }

      // District
      if (_selectedDistrictName != null) {
        final selectedZone = _zones.firstWhere(
          (zone) => zone['district_name'] == _selectedDistrictName,
          orElse: () => {'zone_id': _incident['zone_id']},
        );
        if (selectedZone['zone_id'] != _incident['zone_id']) {
          updateData['zone_id'] = selectedZone['zone_id'];
        }
      }

      // Description
      if (_editingDescription && _descriptionController.text != (_incident['description'] ?? '')) {
        updateData['description'] = _descriptionController.text;
      }

      // Status
      if (_selectedStatus != null && _selectedStatus != _incident['incident_status']) {
        updateData['incident_status'] = _selectedStatus;
        
        // Set timestamp based on status change - record ALL status transitions
        final oldStatus = _incident['incident_status'] as String?;
        final now = DateTime.now().toIso8601String();
        
        if (_selectedStatus == 'In Progress' && oldStatus != 'In Progress') {
          updateData['in_progress_at'] = now;
        } else if (_selectedStatus == 'Resolved' && oldStatus != 'Resolved') {
          updateData['resolved_at'] = now;
          // Clear other terminal timestamps when resolving
          updateData['cancelled_at'] = null;
        } else if (_selectedStatus == 'Cancelled' && oldStatus != 'Cancelled') {
          updateData['cancelled_at'] = now;
          // Clear other terminal timestamps when cancelling
          updateData['resolved_at'] = null;
        } else if (_selectedStatus == 'Reported' && oldStatus != 'Reported') {
          // If reverting to reported, don't clear other timestamps - keep audit trail
        }
      }

      if (updateData.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      await _supabase
          .from('incidents')
          .update(updateData)
          .eq('incident_id', _incident['incident_id']);

      await Future.delayed(const Duration(milliseconds: 500));
      await _refreshIncidentData();

      setState(() {
        _selectedType = null;
        _selectedStatus = null;
        _selectedDistrictName = null;
        _editingDescription = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Changes saved successfully'),
            backgroundColor: Color(0xFF43A047),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving changes: $e')),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshIncidentData() async {
    try {
      final response = await _supabase
          .from('incidents')
          .select('*, zones(district_name)')
          .eq('incident_id', _incident['incident_id'])
          .single();

      setState(() {
        _incident = response;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error refreshing data: $e')));
      }
    }
  }

  Future<void> _deleteIncident() async {
    final confirmed = await ConfirmationModal.show(
      context: context,
      title: 'Delete Incident',
      message: 'Are you sure you want to delete this incident? This action cannot be undone.',
      confirmLabel: 'Delete',
      isDangerous: true,
    );

    if (confirmed != true) return;

    try {
      setState(() {
        _isLoading = true;
      });

      // Soft delete by setting deleted_at timestamp
      await _supabase
          .from('incidents')
          .update({'deleted_at': DateTime.now().toIso8601String()})
          .eq('incident_id', _incident['incident_id']);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Incident deleted successfully'),
            backgroundColor: Color(0xFF43A047),
          ),
        );
        // Return to dashboard with deleted flag
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting incident: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final districtName =
        (_incident['zones'] != null
            ? _incident['zones']['district_name']
            : null) ??
        'Zone ${_incident['zone_id']}';

    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, false);
        return false;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFFAFAFA),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Back and Delete Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context, false),
                          child: const Icon(Icons.arrow_back, color: Color(0xFF2D3436)),
                        ),
                        GestureDetector(
                          onTap: _deleteIncident,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEBEE),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE53935), width: 1),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: const Row(
                              children: [
                                Icon(Icons.delete, size: 16, color: Color(0xFFE53935)),
                                SizedBox(width: 6),
                                Text(
                                  'Delete',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFE53935),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Header with Incident Type (Name)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Incident Type',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF636E72),
                          ),
                        ),
        if (_selectedType != null)
          GestureDetector(
            onTap: () => setState(() => _selectedType = null),
            child: const Icon(
              Icons.close,
              color: Color(0xFF636E72),
              size: 18,
            ),
          )
        else
          GestureDetector(
            onTap: () => _startEditingField('type'),
            child: const Icon(
              Icons.edit,
              color: Color(0xFF636E72),
              size: 18,
            ),
          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_selectedType != null)
                      _buildTypeEditField()
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFE8CC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFFFB84D), width: 1),
                              ),
                              child: Text(
                                _incident['incident_type'],
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFE5A350),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),

                    // Status Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Status',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF636E72),
                          ),
                        ),
                        if (_selectedStatus != null)
                          GestureDetector(
                            onTap: () => setState(() => _selectedStatus = null),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFF636E72),
                              size: 18,
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: () => _startEditingField('status'),
                            child: const Icon(
                              Icons.edit,
                              color: Color(0xFF636E72),
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_selectedStatus != null)
                      _buildStatusEditField()
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            _buildStatusBadgeSmall(_incident['incident_status']),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),

                    // Location Section with Edit Icon
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Location',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF636E72),
                          ),
                        ),
                        if (_selectedDistrictName != null)
                          GestureDetector(
                            onTap: () => setState(() => _selectedDistrictName = null),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFF636E72),
                              size: 18,
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: () => _startEditingField('district'),
                            child: const Icon(
                              Icons.edit,
                              color: Color(0xFF636E72),
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_selectedDistrictName != null)
                      _buildDistrictEditField()
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              color: const Color(0xFF636E72),
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'District',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF636E72),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    districtName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF2D3436),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),

                    // Description Section with Edit Icon
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Description',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF636E72),
                          ),
                        ),
                        if (_editingDescription)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _editingDescription = false;
                                _descriptionController.text = _incident['description'] ?? '';
                              });
                            },
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFF636E72),
                              size: 18,
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: () => _startEditingField('description'),
                            child: const Icon(
                              Icons.edit,
                              color: Color(0xFF636E72),
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_editingDescription)
                      _buildDescriptionEditField()
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          _incident['description'] ?? 'No description provided',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF2D3436),
                            height: 1.6,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),

                    // Timeline Section
                    Text(
                      'Timeline',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF636E72),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          // Reported - always shown
                          _buildTimelineItem(
                            'Reported',
                            DateFormatter.formatDateTime(
                              _incident['reported_at'],
                            ),
                            Icons.check_circle,
                            const Color(0xFFFF9800),
                          ),
                          // In Progress - shown if it has a timestamp
                          if (_incident['in_progress_at'] != null)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                                  child: Divider(color: Colors.grey[200]),
                                ),
                                _buildTimelineItem(
                                  'In Progress',
                                  DateFormatter.formatDateTime(
                                    _incident['in_progress_at'],
                                  ),
                                  Icons.hourglass_bottom,
                                  const Color(0xFF2196F3),
                                ),
                              ],
                            ),
                          // Resolved - shown only if terminal status is Resolved
                          if (_incident['incident_status'] == 'Resolved' && _incident['resolved_at'] != null)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                                  child: Divider(color: Colors.grey[200]),
                                ),
                                _buildTimelineItem(
                                  'Resolved',
                                  DateFormatter.formatDateTime(
                                    _incident['resolved_at'],
                                  ),
                                  Icons.check_circle,
                                  const Color(0xFF43A047),
                                ),
                              ],
                            ),
                          // Cancelled - shown only if terminal status is Cancelled
                          if (_incident['incident_status'] == 'Cancelled' && _incident['cancelled_at'] != null)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                                  child: Divider(color: Colors.grey[200]),
                                ),
                                _buildTimelineItem(
                                  'Cancelled',
                                  DateFormatter.formatDateTime(
                                    _incident['cancelled_at'],
                                  ),
                                  Icons.cancel,
                                  const Color(0xFFE53935),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Save/Cancel Buttons (shown when changes are made)
                    if (_selectedType != null || _selectedStatus != null || _selectedDistrictName != null || _editingDescription && _descriptionController.text != (_incident['description'] ?? ''))
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: _cancelAllChanges,
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey[300]!, width: 1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF636E72),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: () async {
                              final confirmed = await ConfirmationModal.show(
                                context: context,
                                title: 'Save Changes',
                                message: 'Are you sure you want to save these changes to the incident?',
                                confirmLabel: 'Save',
                              );
                              if (confirmed == true && mounted) {
                                _saveAllChanges();
                              }
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFFD770), Color(0xFFFFC94D)],
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              child: const Text(
                                'Save Changes',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStatusBadgeSmall(String status) {
    Color bgColor;
    Color textColor;
    
    switch (status) {
      case 'Reported':
        bgColor = const Color(0xFFFFF4E6);
        textColor = const Color(0xFFFF9800);
        break;
      case 'In Progress':
        bgColor = const Color(0xFFE3F2FD);
        textColor = const Color(0xFF1976D2);
        break;
      case 'Resolved':
        bgColor = const Color(0xFFE8F5E9);
        textColor = const Color(0xFF43A047);
        break;
      case 'Cancelled':
        bgColor = const Color(0xFFFFEBEE);
        textColor = const Color(0xFFE53935);
        break;
      default:
        bgColor = const Color(0xFFF5F5F5);
        textColor = const Color(0xFF424242);
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildTimelineItem(
    String title,
    String time,
    IconData icon,
    Color color,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Color(0xFF2D3436),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                time,
                style: const TextStyle(
                  color: Color(0xFF636E72),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTypeEditField() {
    return AdvancedDropdown(
      labelText: 'Incident Type',
      value: _selectedType,
      items: _incidentTypeOptions,
      onChanged: (newType) {
        setState(() {
          _selectedType = newType;
        });
      },
    );
  }

  Widget _buildDistrictEditField() {
    return AdvancedDropdown(
      labelText: 'District Name',
      value: _selectedDistrictName,
      items: _zones.map((zone) => zone['district_name'] as String).toList(),
      onChanged: (newDistrict) {
        setState(() {
          _selectedDistrictName = newDistrict;
        });
      },
    );
  }

  Widget _buildDescriptionEditField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: TextFormField(
        controller: _descriptionController,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
        maxLines: 4,
        minLines: 3,
        onChanged: (_) {
          setState(() {});
        },
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFF2D3436),
        ),
      ),
    );
  }

  Widget _buildStatusEditField() {
    return AdvancedDropdown(
      labelText: 'Status',
      value: _selectedStatus,
      items: _statusOptions,
      onChanged: (newStatus) {
        setState(() {
          _selectedStatus = newStatus;
        });
      },
    );
  }


}
