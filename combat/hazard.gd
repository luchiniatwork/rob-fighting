@abstract
class_name ArenaHazard
extends Node3D

var cooldown := 0.0


@abstract func reset() -> void
@abstract func advance(delta: float) -> void
@abstract func contact(body: Fighter) -> CombatImpact
