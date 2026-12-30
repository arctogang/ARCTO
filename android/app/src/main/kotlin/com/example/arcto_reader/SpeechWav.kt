package com.example.arcto_reader

import java.io.File
import java.io.RandomAccessFile

/** Joins PCM audio from Android's TTS file synthesis without loading articles into RAM. */
internal class SpeechWav(private val output: File) {
    private var format: ByteArray? = null
    private var written = 0L

    fun append(segment: File) {
        RandomAccessFile(segment, "r").use { input ->
            require(input.length() >= 44 && input.readInt() == RIFF)
            input.skipBytes(4)
            require(input.readInt() == WAVE)
            var segmentFormat: ByteArray? = null
            while (input.filePointer + 8 <= input.length()) {
                val type = input.readInt()
                val size = Integer.reverseBytes(input.readInt()).toLong() and 0xffffffffL
                val start = input.filePointer
                require(size <= input.length() - start)
                if (type == FMT) {
                    require(size in 16..256)
                    segmentFormat = ByteArray(size.toInt()).also(input::readFully)
                } else if (type == DATA) {
                    val fmt = requireNotNull(segmentFormat)
                    require(size > 0 && size % 2 == 0L && written + size < 0x7fffff00)
                    val current = format
                    require(current == null || current.contentEquals(fmt))
                    RandomAccessFile(output, "rw").use { file ->
                        if (current == null) {
                            file.setLength(0)
                            file.writeInt(RIFF); file.writeInt(0); file.writeInt(WAVE)
                            file.writeInt(FMT); file.writeInt(Integer.reverseBytes(fmt.size)); file.write(fmt)
                            file.writeInt(DATA); file.writeInt(0)
                            format = fmt
                        }
                        file.seek(file.length())
                        val buffer = ByteArray(32 * 1024)
                        var remaining = size
                        while (remaining > 0) {
                            val count = minOf(remaining, buffer.size.toLong()).toInt()
                            input.readFully(buffer, 0, count)
                            file.write(buffer, 0, count)
                            remaining -= count
                        }
                    }
                    written += size
                    return
                }
                input.seek(start + size + (size % 2))
            }
            error("Missing WAV audio")
        }
    }

    fun commit(destination: File) {
        val fmt = requireNotNull(format)
        RandomAccessFile(output, "rw").use { file ->
            file.seek(4)
            file.writeInt(Integer.reverseBytes((file.length() - 8).toInt()))
            file.seek(24L + fmt.size)
            file.writeInt(Integer.reverseBytes(written.toInt()))
        }
        check(output.renameTo(destination))
    }

    companion object {
        private const val RIFF = 0x52494646
        private const val WAVE = 0x57415645
        private const val FMT = 0x666d7420
        private const val DATA = 0x64617461
    }
}
