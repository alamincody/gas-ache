package com.gasache.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: home area, its gas status, and three one-tap report
 * buttons. Taps run Dart in the background (widgetBackgroundCallback) without
 * opening the app. All text comes from the app, already translated.
 */
class GasWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.gas_widget)
            val hasArea = widgetData.getBoolean("has_area", false)
            val state = widgetData.getString("gas_state", "unknown") ?: "unknown"
            val message = widgetData.getString("message", "") ?: ""

            views.setTextViewText(R.id.widget_area, widgetData.getString("area_name", context.getString(R.string.widget_open_app)))
            views.setTextViewText(R.id.widget_title, widgetData.getString("gas_title", context.getString(R.string.widget_gas)))
            views.setTextViewText(R.id.widget_status, widgetData.getString("gas_label", "—"))
            views.setTextViewText(R.id.widget_meta, widgetData.getString("gas_meta", ""))
            views.setTextViewText(R.id.btn_ache, widgetData.getString("btn_ache", "On"))
            views.setTextViewText(R.id.btn_low, widgetData.getString("btn_low", "Low"))
            views.setTextViewText(R.id.btn_nai, widgetData.getString("btn_nai", "Off"))
            views.setTextViewText(R.id.widget_message, message)
            views.setViewVisibility(R.id.widget_message, if (message.isEmpty()) View.GONE else View.VISIBLE)

            val (pill, color) = when (state) {
                "ache" -> R.drawable.pill_ache to R.color.ache_fg
                "low" -> R.drawable.pill_low to R.color.low_fg
                "nai" -> R.drawable.pill_nai to R.color.nai_fg
                else -> R.drawable.pill_unknown to R.color.unknown_fg
            }
            views.setInt(R.id.widget_status, "setBackgroundResource", pill)
            views.setTextColor(R.id.widget_status, context.getColor(color))

            views.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
            )

            if (hasArea) {
                views.setViewVisibility(R.id.widget_buttons, View.VISIBLE)
                views.setViewVisibility(R.id.widget_refresh, View.VISIBLE)
                views.setOnClickPendingIntent(R.id.btn_ache, broadcast(context, "gasache://report?state=ache"))
                views.setOnClickPendingIntent(R.id.btn_low, broadcast(context, "gasache://report?state=low"))
                views.setOnClickPendingIntent(R.id.btn_nai, broadcast(context, "gasache://report?state=nai"))
                views.setOnClickPendingIntent(R.id.widget_refresh, broadcast(context, "gasache://refresh"))
            } else {
                views.setViewVisibility(R.id.widget_buttons, View.GONE)
                views.setViewVisibility(R.id.widget_refresh, View.GONE)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    private fun broadcast(context: Context, uri: String) =
        HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse(uri))
}
