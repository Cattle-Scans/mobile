import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  final supabase = Supabase.instance.client;
  final emailController = TextEditingController();
  final otpController = TextEditingController();

  bool otpSent = false;
  bool loading = false;

  List<Map<String, dynamic>> scans = [];
  bool scansLoading = false;
  bool hasMore = true;
  int limit = 10;
  int offset = 0;
  final ScrollController _scrollController = ScrollController();

  String filterConfirmed = "all";
  bool filterFlagged = false;
  String sortOrder = "latest";
  String? expandedId;

  @override
  void initState() {
    super.initState();
    _fetchMoreScans();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          !scansLoading &&
          hasMore) {
        _fetchMoreScans();
      }
    });
  }

  Future<void> _sendOtp() async {
    setState(() => loading = true);
    try {
      await supabase.auth.signInWithOtp(email: emailController.text);
      setState(() => otpSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ OTP sent! Check your email.")),
      );
    } catch (e) {
      final msg = (e is AuthException)
          ? e.message
          : (e is PostgrestException)
              ? e.message
              : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Error sending OTP: $msg")),
      );
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> _verifyOtp() async {
    setState(() => loading = true);
    try {
      final res = await supabase.auth.verifyOTP(
        email: emailController.text,
        token: otpController.text,
        type: OtpType.email,
      );

      if (res.session != null) {
        await _fetchMoreScans(refresh: true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("🎉 Login successful!")),
        );
      }
    } catch (e) {
      final msg = (e is AuthException)
          ? e.message
          : (e is PostgrestException)
              ? e.message
              : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Login failed: $msg")),
      );
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> _fetchMoreScans({bool refresh = false}) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    if (refresh) {
      setState(() {
        scans.clear();
        offset = 0;
        hasMore = true;
      });
    }

    setState(() => scansLoading = true);

    try {
      final response = await supabase
          .from("cattle_scans")
          .select("""
            id, image_url, ai_prediction, flagged_for_inspection, created_at, comment
          """)
          .eq("scanned_by_user_id", user.id)
          .order("created_at", ascending: sortOrder == "oldest")
          .range(offset, offset + limit - 1);

      if (response.isEmpty) {
        setState(() => hasMore = false);
      } else {
        final List<Map<String, dynamic>> enriched = [];
        for (final scan in response) {
          final confirmed = await supabase
              .from("confirmed_cattle_breeds")
              .select("breed")
              .eq("scan_id", scan["id"])
              .maybeSingle();
          enriched.add({
            ...scan,
            "confirmed_breed": confirmed?["breed"],
          });
        }

        setState(() {
          scans.addAll(enriched);
          offset += limit;
        });
      }
    } catch (e) {
      final msg = (e is PostgrestException) ? e.message : e.toString();
      debugPrint("❌ Error fetching scans: $msg");
    } finally {
      setState(() => scansLoading = false);
    }
  }

  // ------------------- Scan Card -------------------
  Widget _buildScanCard(Map<String, dynamic> scan) {
    final preds = scan["ai_prediction"] != null
        ? (scan["ai_prediction"] is String
            ? []
            : List<Map<String, dynamic>>.from(scan["ai_prediction"]))
        : [];

    final isExpanded = expandedId == scan["id"];
    final formattedDate = scan["created_at"] != null
        ? DateFormat("d MMM yyyy, h:mm a")
            .format(DateTime.parse(scan["created_at"]).toLocal())
        : "Unknown Date";

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 3,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() {
          expandedId = isExpanded ? null : scan["id"];
        }),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.green.shade100,
                    child: const Icon(Icons.document_scanner,
                        color: Colors.green),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formattedDate,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                        Text(
                          scan["confirmed_breed"] != null
                              ? "✅ Confirmed: ${scan["confirmed_breed"]}"
                              : "⨯ Not confirmed",
                          style: TextStyle(
                              fontSize: 13,
                              color: scan["confirmed_breed"] != null
                                  ? Colors.green.shade700
                                  : Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  Icon(isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey),
                ],
              ),

              // Expanded section
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                child: isExpanded
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          if (scan["image_url"] != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                scan["image_url"],
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 180,
                                  color: Colors.grey.shade200,
                                  child: const Icon(Icons.broken_image,
                                      size: 48, color: Colors.grey),
                                ),
                              ),
                            ),
                          if (preds.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            const Text("Predictions:",
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14)),
                            ...preds.map((p) => Text(
                                "• ${p["label"]} – ${(p["confidence"] as num).toStringAsFixed(2)}%")),
                          ],
                          if (scan["comment"] != null) ...[
                            const SizedBox(height: 8),
                            Text("💬 ${scan["comment"]}",
                                style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontStyle: FontStyle.italic)),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Switch(
                                value:
                                    scan["flagged_for_inspection"] == true,
                                activeColor: Colors.orange.shade400,
                                onChanged: (val) async {
                                  await supabase
                                      .from("cattle_scans")
                                      .update({"flagged_for_inspection": val})
                                      .eq("id", scan["id"]);
                                  setState(() {
                                    scan["flagged_for_inspection"] = val;
                                  });
                                },
                              ),
                              Text(
                                scan["flagged_for_inspection"] == true
                                    ? "🚩 Marked for inspection"
                                    : "Not flagged",
                                style: TextStyle(
                                  color:
                                      scan["flagged_for_inspection"] == true
                                          ? Colors.orange.shade700
                                          : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              )
            ],
          ),
        ),
      ),
    );
  }

  // ------------------- Filters -------------------
  Widget _buildFilters() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: const Text("All"),
          selected: filterConfirmed == "all",
          onSelected: (_) => setState(() => filterConfirmed = "all"),
        ),
        ChoiceChip(
          label: const Text("Confirmed"),
          selected: filterConfirmed == "confirmed",
          onSelected: (_) => setState(() => filterConfirmed = "confirmed"),
        ),
        ChoiceChip(
          label: const Text("Unconfirmed"),
          selected: filterConfirmed == "unconfirmed",
          onSelected: (_) => setState(() => filterConfirmed = "unconfirmed"),
        ),
        ChoiceChip(
          label: Text(sortOrder == "latest" ? "Latest" : "Oldest"),
          selected: true,
          onSelected: (_) {
            setState(() {
              sortOrder = sortOrder == "latest" ? "oldest" : "latest";
              scans.clear();
              offset = 0;
              hasMore = true;
              _fetchMoreScans();
            });
          },
        ),
        FilterChip(
          label: const Text("Flagged"),
          selected: filterFlagged,
          onSelected: (v) {
            setState(() {
              filterFlagged = v;
            });
          },
          selectedColor: Colors.orange.shade100,
          checkmarkColor: Colors.orange.shade700,
        ),
      ],
    );
  }

  // ------------------- Build -------------------
  @override
  Widget build(BuildContext context) {
    final session = supabase.auth.currentSession;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: session != null ? _buildDashboard(session) : _buildLogin(),
    );
  }

  // ------------------- DASHBOARD -------------------
  Widget _buildDashboard(Session session) {
    final user = session.user;
    final userId = user.userMetadata?["id"] ?? "N/A";
    final filtered = _applyFilters(scans);

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text("My Account"),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _openAdminPortal,
            icon: const Icon(Icons.admin_panel_settings),
            tooltip: "Admin Portal",
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _fetchMoreScans(refresh: true),
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(25, 25, 25, 300), // bigger gap
          children: [
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.person, size: 60, color: Colors.green),
                    const SizedBox(height: 8),
                    Text("User ID: $userId",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    Text("Email: ${user.email ?? 'Unknown'}"),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _signOut,
                      icon: const Icon(Icons.logout),
                      label: const Text("Sign Out"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            Text("Filters", style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _buildFilters(),

            const SizedBox(height: 20),

            Text("Recent Scans",
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),

            if (filtered.isEmpty && !scansLoading)
              const Center(
                  child: Padding(
                padding: EdgeInsets.all(40),
                child: Text("No scans found."),
              )),
            ...filtered.map(_buildScanCard),

            if (scansLoading)
              const Center(
                  child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              )),
            if (!hasMore)
              const Center(
                  child: Padding(
                padding: EdgeInsets.all(20),
                child: Text("No more scans."),
              )),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _applyFilters(List<Map<String, dynamic>> input) {
    return input.where((scan) {
      if (filterConfirmed == "confirmed" && scan["confirmed_breed"] == null) {
        return false;
      }
      if (filterConfirmed == "unconfirmed" && scan["confirmed_breed"] != null) {
        return false;
      }
      if (filterFlagged && scan["flagged_for_inspection"] != true) {
        return false;
      }
      return true;
    }).toList();
  }

  // ------------------- LOGIN -------------------
  Widget _buildLogin() {
    final extraBottomPad = MediaQuery.of(context).padding.bottom + 100.0;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          Column(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: Colors.green.shade100,
                backgroundImage: const AssetImage("assets/image.png"), // ✅ custom logo
              ),
              const SizedBox(height: 16),
              const Text(
                "CattleScan Login",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                "Sign in with your email to continue",
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ],
          ),
          const SizedBox(height: 40),

          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  TextField(
                    controller: emailController,
                    decoration: InputDecoration(
                      labelText: "Email",
                      prefixIcon: const Icon(Icons.email),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (otpSent) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: otpController,
                      decoration: InputDecoration(
                        labelText: "OTP",
                        prefixIcon: const Icon(Icons.lock),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: loading
                          ? null
                          : (otpSent ? _verifyOtp : _sendOtp),
                      icon: Icon(otpSent ? Icons.lock_open : Icons.send),
                      label: Text(otpSent ? "Verify OTP" : "Send OTP"),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  if (loading) ...[
                    const SizedBox(height: 16),
                    const CircularProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          Center(
            child: TextButton.icon(
              onPressed: _openAdminPortal,
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text("Open Admin Portal"),
            ),
          ),
          SizedBox(height: extraBottomPad),
        ],
      ),
    );
  }

  // ------------------- UTILITIES -------------------
  Future<void> _openAdminPortal() async {
    final url = Uri.parse("https://cattlescans.netlify.app/login");
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<void> _signOut() async {
    await supabase.auth.signOut();
    setState(() {
      otpSent = false;
      scans.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("👋 Signed out successfully.")));
  }
}
