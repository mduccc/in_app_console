import 'package:flutter/material.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_rs.dart';

/// Widget to display a single network request item in the list
class NetworkListItem extends StatelessWidget {
  const NetworkListItem({
    required this.networkData,
    required this.onTap,
    super.key,
  });

  final IacNetworkRS networkData;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final response = networkData.response;
    final request = networkData.request;

    Color statusColor;
    if (response.hasError) {
      statusColor = Colors.red;
    } else if (response.isSuccess) {
      statusColor = Colors.green;
    } else {
      statusColor = Colors.orange;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges and duration wrap onto more lines instead of
                  // overflowing, e.g. with large text sizes.
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // HTTP Method Badge
                        _Badge(
                          text: request.method,
                          textColor: Colors.white,
                          backgroundColor: _getMethodColor(request.method),
                        ),
                        // Status Code
                        if (response.statusCode != null)
                          _Badge(
                            text: '${response.statusCode}',
                            textColor: statusColor,
                            backgroundColor: statusColor.withValues(alpha: 0.2),
                            borderColor: statusColor,
                          ),
                        if (response.error != null)
                          _Badge(
                            text: 'ERROR',
                            textColor: Colors.red,
                            backgroundColor: Colors.red.withValues(alpha: 0.2),
                            borderColor: Colors.red,
                          ),
                        // Duration
                        Text(
                          '${response.duration}ms',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Tag
                  if (networkData.dioTag != 'Unknown')
                    Flexible(
                      child: Chip(
                        label: Text(
                          networkData.dioTag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(fontSize: 10, color: Colors.grey[600]),
                        ),
                        backgroundColor: Colors.white,
                        side: BorderSide(color: Colors.grey[200]!),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // URL
              Text(
                networkData.url,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Timestamp
              Text(
                _formatTimestamp(request.sentTime),
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getMethodColor(String method) {
    switch (method.toUpperCase()) {
      case 'GET':
        return Colors.blue;
      case 'POST':
        return Colors.green;
      case 'PUT':
        return Colors.orange;
      case 'DELETE':
        return Colors.red;
      case 'PATCH':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  String _formatTimestamp(DateTime timestamp) {
    return '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}:'
        '${timestamp.second.toString().padLeft(2, '0')}';
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.textColor,
    required this.backgroundColor,
    this.borderColor,
  });

  final String text;
  final Color textColor;
  final Color backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(4),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}
