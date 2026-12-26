package com.tsubuzaki.circlesgo.customevents

import com.sun.net.httpserver.HttpServer
import com.tsubuzaki.circlesgo.customevents.sharing.MapRelayClient
import java.net.InetSocketAddress
import java.util.concurrent.CopyOnWriteArrayList

/** A relay on this machine that gives every request the same answer. */
class TestRelay(var status: Int = 204, var body: ByteArray = ByteArray(0)) : AutoCloseable {

    val requests = CopyOnWriteArrayList<Pair<String, ByteArray>>()

    private val server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0).apply {
        createContext("/") { exchange ->
            requests.add("${exchange.requestMethod} ${exchange.requestURI}" to exchange.requestBody.readBytes())
            exchange.sendResponseHeaders(status, if (status == 204 || body.isEmpty()) -1 else body.size.toLong())
            if (status != 204 && body.isNotEmpty()) exchange.responseBody.write(body)
            exchange.close()
        }
        start()
    }

    val client = MapRelayClient("ws://127.0.0.1:${server.address.port}") { _, _ -> null }

    fun answer(status: Int, body: String = "") {
        this.status = status
        this.body = body.toByteArray()
    }

    override fun close() = server.stop(0)
}
