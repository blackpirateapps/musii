package com.blackpirateapps.musii

import android.app.Activity
import android.app.Dialog
import android.net.Uri
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout

internal class YouTubeMusicSignIn(
    activity: Activity,
    private val complete: (cookie: String?, error: String?) -> Unit,
) {
    private val dialog = Dialog(activity, android.R.style.Theme_DeviceDefault_NoActionBar)
    private val layout = LinearLayout(activity).apply {
        orientation = LinearLayout.VERTICAL
        addView(Button(activity).apply {
            setText(android.R.string.cancel)
            setOnClickListener { finish() }
        })
    }
    private var cookies: CookieManager? = null
    private var webView: WebView? = null
    private var finished = false

    fun show() {
        runCatching {
            dialog.setContentView(layout)
            dialog.setOnDismissListener { finish() }
            dialog.show()
            dialog.window?.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
            val manager = CookieManager.getInstance()
            cookies = manager
            manager.setAcceptCookie(true)
            manager.removeAllCookies {
                if (!finished) {
                    runCatching { openPage(manager) }.onFailure { finish(error = "sign_in") }
                }
            }
        }.onFailure { finish(error = "sign_in") }
    }

    private fun openPage(manager: CookieManager) {
        val view = WebView(layout.context)
        webView = view
        manager.setAcceptThirdPartyCookies(view, true)
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
        }
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                request.isForMainFrame && !trusted(request.url)

            override fun onPageFinished(view: WebView, url: String) {
                val uri = Uri.parse(url)
                if (!trusted(uri) || uri.host != "music.youtube.com") return
                val cookie = manager.getCookie(YouTubeMusicSession.ORIGIN)
                if (YouTubeMusicSession.fromCookie(cookie) != null) {
                    finish(cookie = cookie)
                } else {
                    finish(error = "sign_in")
                }
            }

            override fun onReceivedError(
                view: WebView,
                request: WebResourceRequest,
                error: WebResourceError,
            ) {
                if (request.isForMainFrame) finish(error = "network")
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                finish(error = "sign_in")
                return true
            }
        }
        layout.addView(view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        view.loadUrl(SIGN_IN_URL)
    }

    private fun trusted(uri: Uri): Boolean = uri.scheme == "https" && uri.userInfo == null &&
        (uri.port == -1 || uri.port == 443) && uri.host in SIGN_IN_HOSTS

    fun finish(cookie: String? = null, error: String? = null) {
        if (finished) return
        finished = true
        webView?.let { view ->
            layout.removeView(view)
            view.destroy()
        }
        webView = null
        dialog.dismiss()
        val manager = cookies
        if (manager == null) {
            complete(cookie, error)
        } else {
            manager.removeAllCookies {
                manager.flush()
                complete(cookie, error)
            }
        }
    }

    private companion object {
        val SIGN_IN_HOSTS = setOf(
            "accounts.google.com", "myaccount.google.com", "consent.google.com",
            "accounts.youtube.com", "youtube.com", "www.youtube.com", "m.youtube.com",
            "music.youtube.com", "consent.youtube.com",
        )
        val SIGN_IN_URL = Uri.parse("https://accounts.google.com/ServiceLogin").buildUpon()
            .appendQueryParameter("ltmpl", "music")
            .appendQueryParameter("service", "youtube")
            .appendQueryParameter("uilel", "3")
            .appendQueryParameter("passive", "true")
            .appendQueryParameter(
                "continue",
                Uri.parse("https://www.youtube.com/signin").buildUpon()
                    .appendQueryParameter("action_handle_signin", "true")
                    .appendQueryParameter("app", "desktop")
                    .appendQueryParameter("next", "${YouTubeMusicSession.ORIGIN}/")
                    .build().toString(),
            )
            .build().toString()
    }
}
