import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import '../../domain/entities/food.dart';
import '../pages/add_food_page.dart';
import '../pages/food_detail_page.dart';
import '../pages/home_page.dart';

part 'app_router.gr.dart';

@AutoRouterConfig(replaceInRouteName: 'Page,Route')
class AppRouter extends RootStackRouter {
  @override
  List<AutoRoute> get routes => [
        AutoRoute(page: HomeRoute.page, initial: true, path: '/'),
        AutoRoute(page: AddFoodRoute.page, path: '/add-food'),
        AutoRoute(page: FoodDetailRoute.page, path: '/food-detail'),
      ];
}
