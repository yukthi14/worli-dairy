import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../bloc/admin_bloc.dart';

class RidersRoutesPage extends StatelessWidget {
  const RidersRoutesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riders & Routes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: () => _openAddRiderDialog(context),
          ),
        ],
      ),
      body: BlocBuilder<AdminBloc, AdminState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Active Riders',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyBlue,
                ),
              ),
              const SizedBox(height: 8),
              ...state.riders.map((rider) {
                final assignedCount = state.customers
                    .where((c) => c.assignedRiderId == rider.uid)
                    .length;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.navyBlue,
                        child: Icon(Icons.delivery_dining_rounded,
                            color: AppColors.white),
                      ),
                      title: Text(rider.name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${rider.phone} • ${rider.neighborhood}'),
                      trailing: Text(
                        '$assignedCount stops',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyBlue,
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              const Text(
                'Customer Route Assignment',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navyBlue,
                ),
              ),
              const SizedBox(height: 8),
              ...state.customers.map(
                (cust) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text('${cust.name} (Stop #${cust.stopOrder})'),
                      subtitle: Text(cust.address),
                      trailing: DropdownButton<String>(
                        value: state.riders
                                .any((r) => r.uid == cust.assignedRiderId)
                            ? cust.assignedRiderId
                            : (state.riders.isNotEmpty
                                ? state.riders.first.uid
                                : null),
                        underline: const SizedBox.shrink(),
                        items: state.riders
                            .map((r) => DropdownMenuItem(
                                  value: r.uid,
                                  child: Text(r.name.split(' ').first),
                                ))
                            .toList(),
                        onChanged: (riderId) {
                          if (riderId != null) {
                            context.read<AdminBloc>().add(
                                  AdminCustomerAssigned(
                                    customerUid: cust.uid,
                                    riderId: riderId,
                                    stopOrder: cust.stopOrder,
                                  ),
                                );
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openAddRiderDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+9199000000');
    final areaCtrl = TextEditingController(text: 'Koramangala');
    final bloc = context.read<AdminBloc>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Rider'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Rider Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              decoration: const InputDecoration(labelText: 'Phone Number'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: areaCtrl,
              decoration: const InputDecoration(labelText: 'Route Area'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) {
                bloc.add(
                  AdminRiderAdded(
                    name: nameCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    neighborhood: areaCtrl.text.trim(),
                  ),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}
