import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/prototype/prototype_game.dart';

void main() {
  test('faster right answers earn more points', () {
    expect(PrototypeGame.pointsFor(15), 250);
    expect(PrototypeGame.pointsFor(0), 100);
  });

  test('a demo game rotates players and ranks by score', () {
    final g = PrototypeGame();
    final first = g.currentPlayer;
    g.index++;
    expect(g.currentPlayer, isNot(first));
    g.players[2].score = 500;
    expect(g.ranking.first, g.players[2]);
  });
}
