// lib/control/widgets/star_rating_widget.dart
//
// Widget reutilizable para mostrar y capturar calificaciones por estrellas.

import 'package:flutter/material.dart';

/// Muestra N estrellas llenas y (5-N) vacias. Solo lectura.
class StarRatingDisplay extends StatelessWidget {
  const StarRatingDisplay({
    super.key,
    required this.rating,
    this.size = 16,
    this.color = const Color(0xFFFFC107),
  });

  final double rating;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fullStars = rating.floor();
    final hasHalf = (rating - fullStars) >= 0.25 && (rating - fullStars) < 0.75;
    final roundedHalf = (rating - fullStars) >= 0.75 ? 1 : 0;
    final full = fullStars + roundedHalf;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < 5; i++)
          Icon(
            i < full
                ? Icons.star
                : (i == full && hasHalf ? Icons.star_half : Icons.star_border),
            size: size,
            color: color,
          ),
        const SizedBox(width: 4),
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(
            fontSize: size * 0.7,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// Permite seleccionar una cantidad de estrellas (1-5) con tap.
class StarRatingInput extends StatefulWidget {
  const StarRatingInput({
    super.key,
    required this.initialRating,
    required this.onChanged,
    this.size = 36,
  });

  final int initialRating;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  State<StarRatingInput> createState() => _StarRatingInputState();
}

class _StarRatingInputState extends State<StarRatingInput> {
  late int _rating = widget.initialRating;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 1; i <= 5; i++)
          GestureDetector(
            onTap: () {
              setState(() => _rating = i);
              widget.onChanged(i);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(
                i <= _rating ? Icons.star : Icons.star_border,
                size: widget.size,
                color: i <= _rating
                    ? const Color(0xFFFFC107)
                    : Colors.grey.shade400,
              ),
            ),
          ),
      ],
    );
  }
}
