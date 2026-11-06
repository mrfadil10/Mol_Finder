import 'package:flutter/material.dart';

class ProteinTile extends StatelessWidget {
  final String ligandId;
  final bool isLoading;
  final VoidCallback onTap;

  const ProteinTile({
    super.key,
    required this.ligandId,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E2836) : const Color(0xFFE0F2F1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF00ADB5).withValues(alpha: 0.4),
              width: 1.5,
            ),
          ),
          child: const Center(
            child: Icon(
              Icons.science_outlined,
              color: Color(0xFF00ADB5),
              size: 22,
            ),
          ),
        ),
        title: Text(
          ligandId,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            letterSpacing: 0.5,
          ),
        ),
        subtitle: Text(
          'RCSB Ligand',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
        trailing: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
        onTap: isLoading ? null : onTap,
      ),
    );
  }
}
