import 'package:flutter/material.dart';

import '../core/auth_service.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../core/utils.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/top_header.dart';

class SavedScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const SavedScreen({super.key, this.onBack});

  @override
  State<SavedScreen> createState() => SavedScreenState();
}

class SavedScreenState extends State<SavedScreen> {
  List<SavedVerse>? _rows;
  bool _failed = false;
  String? _removing;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() async {
    final p = SessionScope.of(context).profile;
    if (p == null) return;
    try {
      final data = await supabase
          .from('deliveries')
          .select('id,delivered_at,scriptures(reference,body)')
          .eq('user_id', p.userId)
          .eq('saved', true)
          .order('delivered_at', ascending: false);
      final rows = <SavedVerse>[];
      for (final d in data) {
        // PostgREST returns the to-one relation as an object (or a one-item list on some schemas).
        var s = d['scriptures'];
        if (s is List) s = s.isEmpty ? null : s.first;
        if (s is! Map) continue;
        rows.add(SavedVerse(
            id: d['id'] as String,
            deliveredAt: parseDate(d['delivered_at']),
            reference: s['reference'] as String? ?? '',
            body: s['body'] as String? ?? ''));
      }
      if (mounted) {
        setState(() {
          _rows = rows;
          _failed = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      toast(context, toAppError(e).message, ToastType.error);
      setState(() => _failed = true);
    }
  }

  Future<void> _remove(SavedVerse v) async {
    final p = SessionScope.of(context).profile!;
    setState(() => _removing = v.id);
    try {
      await supabase
          .from('deliveries')
          .update({'saved': false})
          .eq('id', v.id)
          .eq('user_id', p.userId);
      await load();
    } catch (e) {
      if (mounted) toast(context, toAppError(e).message, ToastType.error);
    } finally {
      if (mounted) setState(() => _removing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dp;
    final rows = _rows;
    final query = _search.text.trim().toLowerCase();
    final filtered = rows
        ?.where((verse) =>
            verse.reference.toLowerCase().contains(query) ||
            verse.body.toLowerCase().contains(query))
        .toList();
    return Column(children: [
      TopHeader(
          caption: 'Divine Passport',
          title: 'Saved Scriptures',
          onBack: widget.onBack),
      Expanded(
        child: PageBody(
          onRefresh: load,
          children: [
            if (_failed && rows == null)
              EmptyCard('Could not load your saved scriptures.', onRetry: load)
            else if (rows == null)
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child:
                      Center(child: CircularProgressIndicator(color: DP.gold)))
            else if (rows.isEmpty)
              DPCard(
                padding: const EdgeInsets.all(26),
                child: Column(children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                        color: const Color(0xFFE5F0FF), shape: BoxShape.circle),
                    child: const Icon(Icons.bookmark_border_rounded,
                        color: DP.blue, size: 27),
                  ),
                  const SizedBox(height: 14),
                  const Text('Your saved scriptures',
                      style:
                          TextStyle(fontFamily: DP.serif, fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    'Keep the words that speak to you close. Save a scripture from Today and it will be waiting here.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: c.muted, height: 1.45, fontSize: 13),
                  ),
                ]),
              )
            else ...[
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search saved scriptures...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              if (filtered!.isEmpty)
                DPCard(
                  padding: const EdgeInsets.all(22),
                  child: Text(
                    'No saved scriptures match “${_search.text.trim()}”.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted, height: 1.4),
                  ),
                )
              else
                for (final v in filtered)
                  DPCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5F0FF),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  v.reference.toUpperCase(),
                                  style: const TextStyle(
                                    color: DP.blue,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: PopupMenuButton<String>(
                                    tooltip: 'Scripture options',
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.more_horiz_rounded,
                                        color: DP.navy2),
                                    onSelected: (action) {
                                      if (action == 'remove') _remove(v);
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'remove',
                                        child: Text('Remove from saved'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.only(left: 14),
                            decoration: const BoxDecoration(
                                border: Border(
                                    left: BorderSide(
                                        color: DP.gold, width: 2.5))),
                            child: SelectableText(
                              v.body,
                              maxLines: 5,
                              textAlign: TextAlign.left,
                              style: const TextStyle(
                                  color: DP.navy,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35),
                            ),
                          ),
                          if (v.deliveredAt != null) ...[
                            const SizedBox(height: 5),
                            Row(children: [
                              const Icon(Icons.calendar_today_outlined,
                                  size: 14, color: DP.navy2),
                              const SizedBox(width: 6),
                              Text(fmtDate(v.deliveredAt),
                                  style:
                                      TextStyle(fontSize: 11, color: c.muted)),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Remove from saved',
                                visualDensity: VisualDensity.compact,
                                onPressed:
                                    _removing == v.id ? null : () => _remove(v),
                                icon: _removing == v.id
                                    ? const SizedBox(
                                        width: 17,
                                        height: 17,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2, color: DP.blue))
                                    : const Icon(Icons.delete_outline_rounded,
                                        color: DP.blue),
                              ),
                            ]),
                          ],
                        ]),
                  ),
            ],
          ],
        ),
      ),
    ]);
  }
}
