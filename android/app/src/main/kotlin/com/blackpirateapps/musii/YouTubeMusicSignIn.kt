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
import android.widget.Toast

internal class YouTubeMusicSignIn(
    activity: Activity,
    private val verify: (YouTubeMusicSession, (Result<Map<String, String>>) -> Unit) -> Unit,
    private val complete: (Map<String, String>?, String?) -> Unit,
) {
    private val dialog = Dialog(activity, android.R.style.Theme_DeviceDefault_NoActionBar)
    private val continueButton = Button(activity).apply {
        setText(R.string.youtube_music_sign_in_continue)
        isEnabled = false
        setOnClickListener {
            if (!checkSession(retry = true)) webView?.loadUrl(MUSIC_HOME)
        }
    }
    private val layout = LinearLayout(activity).apply {
        orientation = LinearLayout.VERTICAL
        addView(LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(Button(activity).apply {
                setText(android.R.string.cancel)
                setOnClickListener { finish() }
            })
            addView(
                continueButton,
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )
        })
    }
    private var cookies: CookieManager? = null
    private var webView: WebView? = null
    private var verifying = false
    private var currentPage: String? = null
    private var rejectedSession: Pair<String, String?>? = null
    private var triedWebRedirect = false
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
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (!request.isForMainFrame || trusted(request.url)) return false
                if (!checkSession() && !triedWebRedirect && isMusicAppRedirect(request.url)) {
                    triedWebRedirect = true
                    view.post { if (!finished) view.loadUrl(MUSIC_HOME) }
                }
                return true
            }

            override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                checkPage(url)
            }

            override fun onPageFinished(view: WebView, url: String?) {
                checkPage(url)
            }

            override fun onReceivedError(
                view: WebView,
                request: WebResourceRequest,
                error: WebResourceError,
            ) {
                if (request.isForMainFrame && !checkSession()) finish(error = "network")
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                finish(error = "sign_in")
                return true
            }
        }
        layout.addView(view, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        continueButton.isEnabled = true
        view.loadUrl(SIGN_IN_URL)
    }

    private fun checkPage(url: String?) {
        if (url == null || !trusted(Uri.parse(url))) return
        currentPage = url
        checkSession()
    }

    private fun checkSession(retry: Boolean = false): Boolean {
        if (finished || verifying) return verifying
        val cookie = cookies?.getCookie(MUSIC_HOME) ?: return false
        val candidate = cookie to currentPage
        if (!retry && rejectedSession == candidate) return false
        val session = YouTubeMusicSession.fromCookie(cookie) ?: return false
        verifying = true
        continueButton.isEnabled = false
        verify(session) { result ->
            if (finished) return@verify
            verifying = false
            continueButton.isEnabled = true
            result.fold(
                onSuccess = { profile -> finish(account = profile + ("cookie" to cookie)) },
                onFailure = {
                    rejectedSession = candidate
                    if (!checkSession()) {
                        Toast.makeText(
                            layout.context, R.string.youtube_music_sign_in_unverified, Toast.LENGTH_SHORT,
                        ).show()
                    }
                },
            )
        }
        return true
    }

    private fun trusted(uri: Uri): Boolean = uri.scheme == "https" && uri.userInfo == null &&
        (uri.port == -1 || uri.port == 443) && uri.host in SIGN_IN_HOSTS

    private fun isMusicAppRedirect(uri: Uri): Boolean {
        if (uri.scheme == "vnd.youtube.music") return true
        if (uri.scheme != "intent" && uri.scheme != "https") return false
        if (uri.scheme == "intent" &&
            uri.fragment?.split(';')?.contains("package=$MUSIC_PACKAGE") == true
        ) return true
        return uri.host == "play.google.com" && uri.path == "/store/apps/details" &&
            uri.getQueryParameter("id") == MUSIC_PACKAGE
    }

    fun finish(account: Map<String, String>? = null, error: String? = null) {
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
            complete(account, error)
        } else {
            manager.removeAllCookies {
                manager.flush()
                complete(account, error)
            }
        }
    }

    private companion object {
        const val MUSIC_HOME = "${YouTubeMusicSession.ORIGIN}/"
        const val MUSIC_PACKAGE = "com.google.android.apps.youtube.music"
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
                    .appendQueryParameter("hl", "en")
                    .appendQueryParameter("next", MUSIC_HOME)
                    .appendQueryParameter("feature", "__FEATURE__")
                    .build().toString(),
            )
            .appendQueryParameter("hl", "en")
            .build().toString()
    }
}
