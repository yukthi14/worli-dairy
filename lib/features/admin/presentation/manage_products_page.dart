import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/models/product.dart';
import '../../../core/widgets/dairy_widgets.dart';
import '../bloc/admin_bloc.dart';

class ManageProductsPage extends StatelessWidget {
  const ManageProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminBloc, AdminState>(
      builder: (context, state) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                const Text(
                  'Products',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navyBlue,
                  ),
                ),
                const Spacer(),
                IconButton.filled(
                  onPressed: () => _openProductDialog(context, null),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...state.products.map(
              (product) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: ProductAvatar(category: product.category),
                    title: Text(
                      product.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyBlue,
                      ),
                    ),
                    subtitle: Text(
                      '${product.unit} • ₹${product.price.toInt()}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined,
                              color: AppColors.navyBlue),
                          onPressed: () => _openProductDialog(context, product),
                        ),
                        Switch(
                          value: product.isActive,
                          activeThumbColor: AppColors.navyBlue,
                          onChanged: (val) => context.read<AdminBloc>().add(
                                AdminProductSaved(
                                    product.copyWith(isActive: val)),
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openProductDialog(BuildContext context, Product? existing) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final unitCtrl = TextEditingController(text: existing?.unit ?? '500 ml');
    final priceCtrl = TextEditingController(
        text: existing != null ? existing.price.toInt().toString() : '60');
    var category = existing?.category ?? ProductCategory.milk;
    final bloc = context.read<AdminBloc>();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Add Product' : 'Edit Product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: unitCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Unit (e.g. 500 ml)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Price (₹)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ProductCategory>(
                  initialValue: category,
                  items: ProductCategory.values
                      .map((c) => DropdownMenuItem(
                            value: c,
                            child: Text(c.name.toUpperCase()),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => category = v);
                  },
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final price = double.tryParse(priceCtrl.text) ?? 60;
                final prod = Product(
                  id: existing?.id ??
                      'prod_${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim().isEmpty
                      ? 'New Dairy Item'
                      : nameCtrl.text.trim(),
                  unit: unitCtrl.text.trim(),
                  price: price,
                  category: category,
                  isActive: existing?.isActive ?? true,
                );
                bloc.add(AdminProductSaved(prod));
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
