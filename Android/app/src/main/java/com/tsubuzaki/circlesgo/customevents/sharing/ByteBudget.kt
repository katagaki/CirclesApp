package com.tsubuzaki.circlesgo.customevents.sharing

import com.tsubuzaki.circlesgo.customevents.CustomEventException
import com.tsubuzaki.circlesgo.customevents.CustomEventException.Reason
import java.io.File
import java.io.InputStream

/** Counts the bytes actually written, since a zip entry can claim any size it likes. */
class ByteBudget(private var remaining: Long) {

    fun copy(input: InputStream, file: File, limit: Long) {
        var copied = 0L
        val buffer = ByteArray(64 * 1024)
        file.outputStream().use { output ->
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                copied += count
                remaining -= count
                if (copied > limit || remaining < 0) throw CustomEventException(Reason.UNREADABLE)
                output.write(buffer, 0, count)
            }
        }
    }
}
