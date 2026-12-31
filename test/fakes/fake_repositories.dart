import 'dart:async';

import 'package:octet_pulse_app/domain/entities/attendance_record.dart';
import 'package:octet_pulse_app/domain/entities/dispatch_task.dart';
import 'package:octet_pulse_app/domain/entities/employee.dart';
import 'package:octet_pulse_app/domain/entities/expense_receipt.dart';
import 'package:octet_pulse_app/domain/entities/field_agent.dart';
import 'package:octet_pulse_app/domain/entities/geofence_zone.dart';
import 'package:octet_pulse_app/domain/entities/leave_request.dart';
import 'package:octet_pulse_app/domain/entities/payroll_record.dart';
import 'package:octet_pulse_app/domain/entities/ptt_channel.dart';
import 'package:octet_pulse_app/domain/entities/route_waypoint.dart';
import 'package:octet_pulse_app/domain/entities/shift_swap_notification.dart';
import 'package:octet_pulse_app/domain/entities/shift_swap_proposal.dart';
import 'package:octet_pulse_app/domain/entities/voip_call_log.dart';
import 'package:octet_pulse_app/domain/entities/voip_recording.dart';
import 'package:octet_pulse_app/domain/entities/voip_telemetry.dart';
import 'package:octet_pulse_app/domain/repositories/attendance_repository.dart';
import 'package:octet_pulse_app/domain/repositories/dispatch_repository.dart';
import 'package:octet_pulse_app/domain/repositories/expense_repository.dart';
import 'package:octet_pulse_app/domain/repositories/geofence_repository.dart';
import 'package:octet_pulse_app/domain/repositories/payroll_repository.dart';
import 'package:octet_pulse_app/domain/repositories/ptt_repository.dart';
import 'package:octet_pulse_app/domain/repositories/shift_swap_repository.dart';
import 'package:octet_pulse_app/domain/repositories/voip_repository.dart';

class FakeAttendanceRepository implements AttendanceRepository {
  List<AttendanceRecord> records = [];
  List<LeaveRequest> leaveRequests = [];

  @override
  Future<List<AttendanceRecord>> getAttendanceHistory() async => records;

  @override
  Future<AttendanceRecord?> getLatestAttendanceRecord() async =>
      records.isNotEmpty ? records.first : null;

  @override
  Future<AttendanceRecord> clockIn({
    required String employeeId,
    required String employeeName,
    required double latitude,
    required double longitude,
    required bool isWithinGeofence,
    required double geofenceDistanceMeters,
    String? livenessAttestationHash,
    bool isBiometricallyVerified = false,
    double? livenessLuxLevel,
  }) async {
    final record = AttendanceRecord(
      id: 'ATT-TEST-1',
      employeeId: employeeId,
      employeeName: employeeName,
      checkInTime: DateTime.now(),
      durationSeconds: 0,
      status: 'Clocked In',
      isWithinGeofence: isWithinGeofence,
      latitude: latitude,
      longitude: longitude,
      geofenceDistanceMeters: geofenceDistanceMeters,
      livenessAttestationHash: livenessAttestationHash,
      isBiometricallyVerified: isBiometricallyVerified,
      livenessLuxLevel: livenessLuxLevel,
    );
    records.insert(0, record);
    return record;
  }

  @override
  Future<AttendanceRecord> toggleBreak({required String recordId}) async {
    final idx = records.indexWhere((r) => r.id == recordId);
    final current = records[idx];
    final updated = current.copyWith(
      status: current.status == 'On Break' ? 'Clocked In' : 'On Break',
    );
    records[idx] = updated;
    return updated;
  }

  @override
  Future<AttendanceRecord> clockOut({required String recordId}) async {
    final idx = records.indexWhere((r) => r.id == recordId);
    final current = records[idx];
    final updated = current.copyWith(
      checkOutTime: DateTime.now(),
      status: 'Clocked Out',
    );
    records[idx] = updated;
    return updated;
  }

  @override
  Future<List<LeaveRequest>> getLeaveRequests() async => leaveRequests;

  @override
  Future<LeaveRequest> submitLeaveRequest(LeaveRequest request) async {
    leaveRequests.insert(0, request);
    return request;
  }

  @override
  Future<LeaveRequest> updateLeaveRequestStatus({
    required String requestId,
    required String status,
    String? approverComment,
  }) async {
    final idx = leaveRequests.indexWhere((r) => r.id == requestId);
    final current = leaveRequests[idx];
    final updated = current.copyWith(
      status: status,
      approverComment: approverComment,
    );
    leaveRequests[idx] = updated;
    return updated;
  }
}

class FakePayrollRepository implements PayrollRepository {
  List<PayrollRecord> records = [];

  @override
  Future<List<PayrollRecord>> getPayrollRecords() async => records;

  @override
  Future<void> runPayrollBatch({required String monthYear}) async {
    for (int i = 0; i < records.length; i++) {
      records[i] = records[i].copyWith(monthYear: monthYear, status: 'Pending');
    }
  }

  @override
  Future<PayrollRecord> disbursePayroll({required String recordId}) async {
    final idx = records.indexWhere((r) => r.id == recordId);
    final current = records[idx];
    final updated = current.copyWith(
      status: 'Disbursed',
      disbursedAt: DateTime.now(),
    );
    records[idx] = updated;
    return updated;
  }

  @override
  Future<PayrollRecord> recalculatePayrollRecord(PayrollRecord record) async =>
      record;
}

class FakeVoipRepository implements VoipRepository {
  final StreamController<VoipTelemetry> _telemetryCtrl =
      StreamController<VoipTelemetry>.broadcast();
  List<Employee> directory = [];
  List<VoipCallLog> logs = [];
  List<VoipRecording> recordings = [];
  bool isRecordingActive = false;

  @override
  Future<List<Employee>> getDirectory() async => directory;

  @override
  Future<List<VoipCallLog>> getCallLogs() async => logs;

  @override
  Stream<VoipTelemetry> getTelemetryStream() => _telemetryCtrl.stream;

  void emitTelemetry(VoipTelemetry telemetry) => _telemetryCtrl.add(telemetry);

  @override
  Future<Map<String, dynamic>> initiateCall({
    required String calleeId,
    required String calleeName,
    String codec = 'OPUS-HD',
  }) async {
    return {
      'status': 'initiated',
      'callId': 'call_fake_123',
      'calleeId': calleeId,
      'calleeName': calleeName,
      'cipher': 'SRTP-AES256',
      'codec': codec,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }

  @override
  Future<Map<String, dynamic>> endCall() async {
    return {
      'status': 'terminated',
      'callId': 'call_fake_123',
      'durationSeconds': 120,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }

  @override
  Future<bool> toggleMute({bool? forceState}) async => forceState ?? true;

  @override
  Future<bool> toggleSpeaker({bool? forceState}) async => forceState ?? true;

  @override
  Future<void> logCompletedCall(VoipCallLog log) async => logs.insert(0, log);

  @override
  Future<List<VoipRecording>> getRecordings() async => recordings;

  @override
  Future<void> saveRecording(VoipRecording recording) async {
    final idx = recordings.indexWhere((r) => r.id == recording.id);
    if (idx >= 0) {
      recordings[idx] = recording;
    } else {
      recordings.insert(0, recording);
    }
  }

  @override
  Future<void> deleteRecording(String recordingId) async {
    recordings.removeWhere((r) => r.id == recordingId);
  }

  @override
  Future<Map<String, dynamic>> startRecording({required String callId}) async {
    isRecordingActive = true;
    return {
      'status': 'recording_active',
      'callId': callId,
      'cipher': 'AES-256-GCM',
      'isRecording': true,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }

  @override
  Future<Map<String, dynamic>> stopRecording() async {
    isRecordingActive = false;
    return {
      'status': 'recording_stopped',
      'isRecording': false,
      'cipher': 'AES-256-GCM',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }

  @override
  Future<bool> toggleRecording({bool? forceState}) async {
    isRecordingActive = forceState ?? !isRecordingActive;
    return isRecordingActive;
  }
}

class FakePttRepository implements PttRepository {
  List<PttChannel> channels = [
    const PttChannel(
      id: 'PTT-GULBERG',
      name: 'Gulberg Dispatch',
      frequencyMhz: 446.025,
      description: 'Half-duplex Gulberg sector dispatch channel.',
      priority: PttChannelPriority.operational,
      activeMembersCount: 14,
    ),
    const PttChannel(
      id: 'PTT-DHA',
      name: 'DHA Operations',
      frequencyMhz: 446.075,
      description: 'DHA Phase 5 & Ring Road operations channel.',
      priority: PttChannelPriority.operational,
      activeMembersCount: 11,
    ),
    const PttChannel(
      id: 'PTT-EMERGENCY',
      name: 'Emergency Response',
      frequencyMhz: 446.150,
      description: 'High-priority emergency preemption channel.',
      priority: PttChannelPriority.emergency,
      activeMembersCount: 26,
    ),
  ];

  List<PttTalkSpurtLog> logs = [];

  @override
  Future<List<PttChannel>> getChannels() async =>
      List<PttChannel>.from(channels);

  @override
  Future<List<PttTalkSpurtLog>> getTalkSpurtLogs({String? channelId}) async {
    final items = channelId == null
        ? List<PttTalkSpurtLog>.from(logs)
        : logs.where((l) => l.channelId == channelId).toList();
    items.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return items;
  }

  @override
  Future<void> logTalkSpurt(PttTalkSpurtLog log) async {
    logs.insert(0, log);
  }

  @override
  Future<void> clearTalkSpurtLogs({String? channelId}) async {
    if (channelId == null) {
      logs.clear();
    } else {
      logs.removeWhere((l) => l.channelId == channelId);
    }
  }
}

class FakeDispatchRepository implements DispatchRepository {
  List<FieldAgent> agents = [];
  List<DispatchTask> tasks = [];
  List<DispatchWaypoint> waypoints = [];

  @override
  Future<List<FieldAgent>> getFieldAgents() async => agents;

  @override
  Future<List<DispatchTask>> getDispatchTasks() async => tasks;

  @override
  Future<void> updateAgentLocation(
    String agentId,
    double lat,
    double lng,
    double speed,
  ) async {}

  @override
  Future<DispatchTask> assignTask(DispatchTask task) async {
    tasks.insert(0, task);
    return task;
  }

  @override
  Future<DispatchTask> updateTaskStatus(String taskId, String status) async {
    final idx = tasks.indexWhere((t) => t.id == taskId);
    final updated = tasks[idx].copyWith(status: status);
    tasks[idx] = updated;
    return updated;
  }

  @override
  Future<List<DispatchWaypoint>> getWaypoints({String? agentId}) async {
    final matches = agentId == null
        ? List<DispatchWaypoint>.from(waypoints)
        : waypoints.where((w) => w.agentId == agentId).toList();
    matches.sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    return matches;
  }

  @override
  Future<DispatchWaypoint> addWaypoint(DispatchWaypoint waypoint) async {
    waypoints.add(waypoint);
    return waypoint;
  }

  @override
  Future<void> saveOptimizedWaypoints(
    String agentId,
    List<DispatchWaypoint> orderedWaypoints,
    List<List<double>> polylineCoordinates,
    int totalEtaMins,
  ) async {
    for (final wp in orderedWaypoints) {
      final idx = waypoints.indexWhere((w) => w.id == wp.id);
      if (idx >= 0) {
        waypoints[idx] = wp;
      } else {
        waypoints.add(wp);
      }
    }
    waypoints.sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    final agentIdx = agents.indexWhere((a) => a.id == agentId);
    if (agentIdx >= 0 && polylineCoordinates.isNotEmpty) {
      final firstPending = orderedWaypoints
          .where((w) => !w.isCompleted)
          .toList();
      agents[agentIdx] = agents[agentIdx].copyWith(
        routeCoordinates: polylineCoordinates,
        destinationName: firstPending.isNotEmpty
            ? firstPending.first.clientName
            : 'All Stops Completed',
        currentEtaMins: firstPending.isNotEmpty
            ? firstPending.first.cumulativeEtaMins
            : totalEtaMins,
      );
    }
  }

  @override
  Future<DispatchWaypoint> toggleWaypointCompletion(
    String waypointId,
    bool isCompleted,
  ) async {
    final idx = waypoints.indexWhere((w) => w.id == waypointId);
    final updated = waypoints[idx].copyWith(isCompleted: isCompleted);
    waypoints[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteWaypoint(String waypointId) async {
    waypoints.removeWhere((w) => w.id == waypointId);
  }
}

class FakeGeofenceRepository implements GeofenceRepository {
  List<GeofenceZone> zones = [];

  @override
  Future<List<GeofenceZone>> getGeofenceZones() async => zones;

  @override
  Future<GeofenceZone?> getActiveGeofenceZone() async {
    final matches = zones.where((z) => z.isActive);
    return matches.isNotEmpty
        ? matches.first
        : (zones.isNotEmpty ? zones.first : null);
  }

  @override
  Future<GeofenceZone> saveGeofenceZone(GeofenceZone zone) async {
    if (zone.isActive) {
      zones = zones.map((z) => z.copyWith(isActive: false)).toList();
    }
    final idx = zones.indexWhere((z) => z.id == zone.id);
    if (idx >= 0) {
      zones[idx] = zone;
    } else {
      zones.insert(0, zone);
    }
    return zone;
  }

  @override
  Future<void> deleteGeofenceZone(String zoneId) async {
    zones.removeWhere((z) => z.id == zoneId);
  }

  @override
  Future<void> setActiveGeofenceZone(String zoneId) async {
    zones = zones.map((z) => z.copyWith(isActive: z.id == zoneId)).toList();
  }
}

class FakeShiftSwapRepository implements ShiftSwapRepository {
  List<ShiftSwapProposal> proposals = [];
  List<ShiftSwapNotification> notifications = [];
  final _notifCtrl = StreamController<ShiftSwapNotification>.broadcast();

  @override
  Stream<ShiftSwapNotification> get notificationStream => _notifCtrl.stream;

  void emitNotification(ShiftSwapNotification n) => _notifCtrl.add(n);

  @override
  Future<List<ShiftSwapProposal>> getProposals() async => proposals;

  @override
  Future<ShiftSwapProposal> createProposal(ShiftSwapProposal proposal) async {
    proposals.insert(0, proposal);
    final n = ShiftSwapNotification(
      id: 'NOTIF-${DateTime.now().millisecondsSinceEpoch}',
      proposalId: proposal.id,
      title: 'New Proposal',
      message: 'Shift swap proposed',
      timestamp: DateTime.now(),
    );
    notifications.insert(0, n);
    _notifCtrl.add(n);
    return proposal;
  }

  @override
  Future<ShiftSwapProposal> counterProposal({
    required String proposalId,
    required DateTime newTargetShiftDate,
    required ShiftType newTargetShiftType,
    required String counterReason,
  }) async {
    final idx = proposals.indexWhere((p) => p.id == proposalId);
    final current = proposals[idx];
    final updated = current.copyWith(
      targetShiftDate: newTargetShiftDate,
      targetShiftType: newTargetShiftType,
      counterReason: counterReason,
      status: ShiftSwapStatus.countered,
      updatedAt: DateTime.now(),
    );
    proposals[idx] = updated;
    return updated;
  }

  @override
  Future<ShiftSwapProposal> acceptProposal(String proposalId) async {
    final idx = proposals.indexWhere((p) => p.id == proposalId);
    final current = proposals[idx];
    final updated = current.copyWith(
      status: ShiftSwapStatus.accepted,
      updatedAt: DateTime.now(),
    );
    proposals[idx] = updated;
    return updated;
  }

  @override
  Future<ShiftSwapProposal> approveProposalByLead({
    required String proposalId,
    required String leadName,
  }) async {
    final idx = proposals.indexWhere((p) => p.id == proposalId);
    final current = proposals[idx];
    final updated = current.copyWith(
      status: ShiftSwapStatus.leadApproved,
      approvedByLeadName: leadName,
      updatedAt: DateTime.now(),
    );
    proposals[idx] = updated;
    return updated;
  }

  @override
  Future<ShiftSwapProposal> rejectProposal({
    required String proposalId,
    required String rejectionReason,
  }) async {
    final idx = proposals.indexWhere((p) => p.id == proposalId);
    final current = proposals[idx];
    final updated = current.copyWith(
      status: ShiftSwapStatus.rejected,
      rejectionReason: rejectionReason,
      updatedAt: DateTime.now(),
    );
    proposals[idx] = updated;
    return updated;
  }

  @override
  Future<ShiftSwapProposal> cancelProposal(String proposalId) async {
    final idx = proposals.indexWhere((p) => p.id == proposalId);
    final current = proposals[idx];
    final updated = current.copyWith(
      status: ShiftSwapStatus.cancelled,
      updatedAt: DateTime.now(),
    );
    proposals[idx] = updated;
    return updated;
  }

  @override
  Future<List<ShiftSwapNotification>> getNotifications() async => notifications;

  @override
  Future<void> markNotificationRead(String notificationId) async {
    final idx = notifications.indexWhere((n) => n.id == notificationId);
    if (idx >= 0) {
      notifications[idx] = notifications[idx].copyWith(isRead: true);
    }
  }
}

class FakeExpenseRepository implements ExpenseRepository {
  List<ExpenseReceipt> expenses = [];

  @override
  Future<List<ExpenseReceipt>> getExpenses({String? employeeId}) async {
    if (employeeId != null) {
      return expenses.where((e) => e.employeeId == employeeId).toList();
    }
    return expenses;
  }

  @override
  Future<ExpenseReceipt> saveExpense(ExpenseReceipt receipt) async {
    final idx = expenses.indexWhere((e) => e.id == receipt.id);
    if (idx >= 0) {
      expenses[idx] = receipt;
    } else {
      expenses.insert(0, receipt);
    }
    return receipt;
  }

  @override
  Future<ExpenseReceipt> updateExpenseStatus(
    String receiptId,
    ExpenseStatus status,
  ) async {
    final idx = expenses.indexWhere((e) => e.id == receiptId);
    if (idx < 0) {
      throw Exception('Expense not found');
    }
    final updated = expenses[idx].copyWith(status: status);
    expenses[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteExpense(String receiptId) async {
    expenses.removeWhere((e) => e.id == receiptId);
  }

  @override
  Future<double> getTotalReimbursementUsd() async {
    return expenses
        .where(
          (e) =>
              e.status == ExpenseStatus.submitted ||
              e.status == ExpenseStatus.approved,
        )
        .fold<double>(0.0, (sum, e) => sum + e.usdEquivalent);
  }
}
