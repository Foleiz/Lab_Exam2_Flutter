// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

part of 'app_router.dart';

/// generated route for
/// [AddFoodPage]
class AddFoodRoute extends PageRouteInfo<void> {
  const AddFoodRoute({List<PageRouteInfo>? children})
    : super(AddFoodRoute.name, initialChildren: children);

  static const String name = 'AddFoodRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const AddFoodPage();
    },
  );
}

/// generated route for
/// [FoodDetailPage]
class FoodDetailRoute extends PageRouteInfo<FoodDetailRouteArgs> {
  FoodDetailRoute({Key? key, required Food food, List<PageRouteInfo>? children})
    : super(
        FoodDetailRoute.name,
        args: FoodDetailRouteArgs(key: key, food: food),
        initialChildren: children,
      );

  static const String name = 'FoodDetailRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<FoodDetailRouteArgs>();
      return FoodDetailPage(key: args.key, food: args.food);
    },
  );
}

class FoodDetailRouteArgs {
  const FoodDetailRouteArgs({this.key, required this.food});

  final Key? key;

  final Food food;

  @override
  String toString() {
    return 'FoodDetailRouteArgs{key: $key, food: $food}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! FoodDetailRouteArgs) return false;
    return key == other.key && food == other.food;
  }

  @override
  int get hashCode => key.hashCode ^ food.hashCode;
}

/// generated route for
/// [HomePage]
class HomeRoute extends PageRouteInfo<void> {
  const HomeRoute({List<PageRouteInfo>? children})
    : super(HomeRoute.name, initialChildren: children);

  static const String name = 'HomeRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const HomePage();
    },
  );
}
