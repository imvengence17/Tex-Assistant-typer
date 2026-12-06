package com.voxpilot.vox_pilot

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.inputmethodservice.InputMethodService
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.content.ContextCompat
import java.util.Locale

/**
 * System-wide Android Voice Keyboard (IME) that lets users dictate directly
 * into WhatsApp, YouTube, Chrome, and any other app's active text field.
 */
class VoxPilotInputMethodService : InputMethodService() {
    private var speechRecognizer: SpeechRecognizer? = null
    private var isListening = false
    private var lastInsertedLength = 0
    private var statusTextView: TextView? = null
    private var micButton: Button? = null

    override fun onCreateInputView(): View {
        val density = resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density).toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#0F172A"))
            setPadding(dp(14), dp(12), dp(14), dp(14))
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val title = TextView(this).apply {
            text = "VoxPilot Voice Keyboard"
            setTextColor(Color.parseColor("#38BDF8"))
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            layoutParams = LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f,
            )
        }

        val status = TextView(this).apply {
            text = "Tap Speak to type anywhere"
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 12f
        }
        statusTextView = status

        header.addView(title)
        header.addView(status)
        root.addView(header)

        val micBtn = Button(this).apply {
            text = "Speak"
            setTextColor(Color.WHITE)
            textSize = 16f
            setTypeface(null, Typeface.BOLD)
            isAllCaps = false
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#0284C7"))
                cornerRadius = dp(14).toFloat()
            }
            val params = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(52),
            )
            params.topMargin = dp(10)
            params.bottomMargin = dp(8)
            layoutParams = params
            setOnClickListener { toggleListening() }
        }
        micButton = micBtn
        root.addView(micBtn)

        fun makeActionBtn(
            label: String,
            weight: Float,
            isLast: Boolean = false,
            onClick: () -> Unit,
        ): Button {
            return Button(this).apply {
                text = label
                setTextColor(Color.parseColor("#E2E8F0"))
                textSize = 13f
                isAllCaps = false
                background = GradientDrawable().apply {
                    setColor(Color.parseColor("#1E293B"))
                    cornerRadius = dp(10).toFloat()
                }
                val params = LinearLayout.LayoutParams(0, dp(40), weight)
                if (!isLast) {
                    params.marginEnd = dp(6)
                }
                layoutParams = params
                setOnClickListener { onClick() }
            }
        }

        val punctuationRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            val params = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
            params.bottomMargin = dp(6)
            layoutParams = params
        }

        punctuationRow.addView(makeActionBtn(".", 1f) { commitQuickText(". ") })
        punctuationRow.addView(makeActionBtn(",", 1f) { commitQuickText(", ") })
        punctuationRow.addView(makeActionBtn("?", 1f) { commitQuickText("? ") })
        punctuationRow.addView(
            makeActionBtn("Undo", 1.3f, isLast = true) {
                if (lastInsertedLength > 0) {
                    currentInputConnection?.deleteSurroundingText(lastInsertedLength, 0)
                    lastInsertedLength = 0
                    statusTextView?.text = "Undid last phrase"
                }
            },
        )
        root.addView(punctuationRow)

        val actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        actionsRow.addView(
            makeActionBtn("Keyboard", 1f) {
                val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
                imm.showInputMethodPicker()
            },
        )
        actionsRow.addView(
            makeActionBtn("Space", 1.4f) {
                commitQuickText(" ")
            },
        )
        actionsRow.addView(
            makeActionBtn("Backspace", 1f) {
                currentInputConnection?.deleteSurroundingText(1, 0)
            },
        )
        actionsRow.addView(
            makeActionBtn("Send / Enter", 1.2f, isLast = true) {
                val handled = sendDefaultEditorAction(true)
                if (!handled) {
                    sendDownUpKeyEvents(KeyEvent.KEYCODE_ENTER)
                }
            },
        )

        root.addView(actionsRow)
        return root
    }

    private fun commitQuickText(value: String) {
        currentInputConnection?.commitText(value, 1)
        lastInsertedLength = value.length
    }

    private fun toggleListening() {
        if (isListening) {
            stopListening()
        } else {
            startListening()
        }
    }

    private fun startListening() {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            updateUi(listening = false, status = "Opening VoxPilot for Mic permission...")
            val launchIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(launchIntent)
            return
        }

        try {
            speechRecognizer?.destroy()
            speechRecognizer = if (
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
            ) {
                SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            } else {
                SpeechRecognizer.createSpeechRecognizer(this)
            }

            speechRecognizer?.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    updateUi(listening = true, status = "Listening...")
                }

                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}

                override fun onEndOfSpeech() {
                    updateUi(listening = false, status = "Processing...")
                }

                override fun onError(error: Int) {
                    updateUi(listening = false, status = "Tap Speak to try again")
                }

                override fun onResults(results: Bundle?) {
                    val matches =
                        results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val raw = matches?.firstOrNull()?.trim().orEmpty()
                    if (raw.isNotEmpty()) {
                        val formatted = raw.replaceFirstChar { ch ->
                            if (ch.isLowerCase()) ch.titlecase(Locale.getDefault()) else ch.toString()
                        } + " "
                        currentInputConnection?.commitText(formatted, 1)
                        lastInsertedLength = formatted.length
                        updateUi(listening = false, status = "Inserted text")
                    } else {
                        updateUi(listening = false, status = "No speech detected")
                    }
                }

                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            }
            speechRecognizer?.startListening(intent)
            updateUi(listening = true, status = "Listening...")
        } catch (_: Exception) {
            updateUi(listening = false, status = "Speech recognizer unavailable")
        }
    }

    private fun stopListening() {
        try {
            speechRecognizer?.stopListening()
        } catch (_: Exception) {}
        updateUi(listening = false, status = "Processing...")
    }

    private fun updateUi(listening: Boolean, status: String) {
        isListening = listening
        statusTextView?.text = status
        micButton?.text = if (listening) "Stop Listening" else "Speak"
        (micButton?.background as? GradientDrawable)?.setColor(
            Color.parseColor(if (listening) "#DC2626" else "#0284C7"),
        )
    }

    override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        lastInsertedLength = 0
        updateUi(listening = false, status = "Tap Speak to type anywhere")
    }

    override fun onDestroy() {
        speechRecognizer?.destroy()
        speechRecognizer = null
        super.onDestroy()
    }
}
