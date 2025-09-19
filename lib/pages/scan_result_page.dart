import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ScanResultPage extends StatefulWidget {
  final String scanId;
  final String imageUrl;
  final List<Map<String, dynamic>> predictions;

  const ScanResultPage({
    super.key,
    required this.scanId,
    required this.imageUrl,
    required this.predictions,
  });

  @override
  State<ScanResultPage> createState() => _ScanResultPageState();
}

class _ScanResultPageState extends State<ScanResultPage> {
  final supabase = Supabase.instance.client;
  bool isFlagged = false;
  String comment = "";
  Map<String, dynamic>? breedInfo;
  bool loadingBreed = true;

  @override
  void initState() {
    super.initState();
    _fetchBreedInfo();
  }

  Future<void> _fetchBreedInfo() async {
    try {
      if (widget.predictions.isEmpty) return;
      final top = widget.predictions[0]["label"];
      final res = await supabase
          .from("breeds")
          .select()
          .eq("name", top)
          .maybeSingle();
      setState(() => breedInfo = res);
    } catch (e) {
      final msg = (e is PostgrestException)
          ? e.message
          : (e is StorageException)
              ? e.message
              : e.toString();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("⚠️ Failed to load breed info: $msg")),
      );
    } finally {
      setState(() => loadingBreed = false);
    }
  }

  Future<void> _submitFeedback(bool isHelpful) async {
    try {
      await supabase
          .from("cattle_scans")
          .update({"is_helpful": isHelpful}).eq("id", widget.scanId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(isHelpful ? "👍 Feedback saved" : "👎 Feedback saved"),
            backgroundColor: Colors.green),
      );
    } catch (e) {
      final msg = (e is PostgrestException)
          ? e.message
          : (e is StorageException)
              ? e.message
              : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("⚠️ Failed to submit feedback: $msg")),
      );
    }
  }

  Future<void> _submitComment() async {
    try {
      await supabase
          .from("cattle_scans")
          .update({"comment": comment}).eq("id", widget.scanId);
      setState(() => comment = "");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("💬 Comment saved"), backgroundColor: Colors.green),
      );
    } catch (e) {
      final msg = (e is PostgrestException)
          ? e.message
          : (e is StorageException)
              ? e.message
              : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("⚠️ Failed to save comment: $msg")),
      );
    }
  }

  Future<void> _toggleFlag(bool value) async {
    setState(() => isFlagged = value);
    try {
      await supabase
          .from("cattle_scans")
          .update({"flagged_for_inspection": value}).eq("id", widget.scanId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(value ? "🚩 Marked for inspection" : "✅ Unflagged"),
            backgroundColor: value ? Colors.orange : Colors.green),
      );
    } catch (e) {
      final msg = (e is PostgrestException)
          ? e.message
          : (e is StorageException)
              ? e.message
              : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("⚠️ Failed to update flag: $msg")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPrediction =
        widget.predictions.isNotEmpty ? widget.predictions[0] : null;
    final extraBottomPad = MediaQuery.of(context).padding.bottom + 100.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text(" Scan Results"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Image card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(widget.imageUrl,
                  height: 240,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                        height: 240,
                        color: Colors.grey.shade100,
                        child: const Center(
                            child: Icon(Icons.broken_image,
                                size: 56, color: Colors.grey)),
                      )),
            ),
          ),
          const SizedBox(height: 20),

          if (topPrediction != null) ...[
            Text("${topPrediction["label"]}",
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold, color: Colors.green[700])),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (topPrediction["confidence"] as num) / 100,
              backgroundColor: Colors.grey[200],
              color: Colors.green,
              minHeight: 10,
            ),
            const SizedBox(height: 4),
            Text(
                "${(topPrediction["confidence"] as num).toStringAsFixed(2)}% Confidence",
                style: TextStyle(color: Colors.grey[700])),
          ],

          const Divider(height: 40),

          const Text("All Predictions",
              style: TextStyle(fontWeight: FontWeight.bold)),
          ...widget.predictions.map((p) => ListTile(
                title: Text(p["label"]),
                trailing: Text(
                    "${(p["confidence"] as num).toStringAsFixed(2)}%"),
              )),

          const Divider(height: 40),

          if (loadingBreed)
            const Center(child: CircularProgressIndicator())
          else if (breedInfo != null) ...[
            const Text("Breed Info",
                style: TextStyle(fontWeight: FontWeight.bold)),
            Card(
              margin: const EdgeInsets.symmetric(vertical: 8),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Name: ${breedInfo!["name"]}"),
                    Text("Species: ${breedInfo!["species"]}"),
                    Text("Status: ${breedInfo!["status"]}"),
                    Text("Origin: ${breedInfo!["origin"] ?? "Unknown"}"),
                    Text("Temperament: ${breedInfo!["temperament"]}"),
                    Text("Conservation: ${breedInfo!["conservation_status"]}"),
                  ],
                ),
              ),
            ),
          ],

          const Divider(height: 40),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _submitFeedback(true),
                  icon: const Icon(Icons.thumb_up),
                  label: const Text("Helpful"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _submitFeedback(false),
                  icon: const Icon(Icons.thumb_down),
                  label: const Text("Not Helpful"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),
          TextField(
            decoration: const InputDecoration(
              hintText: "Add a comment...",
              border: OutlineInputBorder(),
            ),
            onChanged: (val) => setState(() => comment = val),
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: comment.isEmpty ? null : _submitComment,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text("Submit Comment"),
          ),

          const SizedBox(height: 20),
          SwitchListTile(
            title: const Text("Flag for Inspection"),
            value: isFlagged,
            onChanged: _toggleFlag,
            activeColor: Colors.orange,
            secondary: const Icon(Icons.flag, color: Colors.orange),
          ),

          SizedBox(height: extraBottomPad),
        ],
      ),
    );
  }
}
