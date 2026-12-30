import 'package:flutter/material.dart';

/// Original title strip from the printed conference proceedings.
class ApmwHeader extends StatelessWidget {
  const ApmwHeader({super.key, required this.onOpenGuide});
  final VoidCallback onOpenGuide;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xffe6c786);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Material(
        color: const Color(0xff201e1a),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xffa58753)),
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpenGuide,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Image.asset('assets/images/apmw/3-7-0.webp',
                    semanticLabel: 'Against Post-Modern World',
                    fit: BoxFit.contain),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                child: Row(children: [
                  Expanded(
                      child: Text('Звенигород · 15–16 октября 2011',
                          style: TextStyle(
                              color: gold,
                              fontSize: 13,
                              fontWeight: FontWeight.w600))),
                  SizedBox(width: 8),
                  Icon(Icons.info_outline,
                      size: 19, color: gold, semanticLabel: 'О конференции'),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
