package com.tsubuzaki.circlesgo.sharedbuys

/** The list mirrors SharedBuysGuestName.swift. */
object SharedBuysGuestName {

    private val names = listOf(
        "Airi", "Akane", "Ako", "Aris", "Aru", "Asuna", "Atsuko", "Ayane", "Azusa",
        "Cherino", "Chiaki", "Chihiro", "Chinatsu", "Chise", "Eimi", "Fubuki", "Fuuka",
        "Hanae", "Hanako", "Hare", "Haruka", "Haruna", "Hasumi", "Hibiki", "Hifumi",
        "Himari", "Hina", "Hinata", "Hiyori", "Hoshino", "Iori", "Iroha", "Izumi",
        "Junko", "Juri", "Kaede", "Kaho", "Kanna", "Kanoe", "Karin", "Kayoko", "Kazusa",
        "Kei", "Kirara", "Kirino", "Koharu", "Kokona", "Kotama", "Kotori", "Maki",
        "Mari", "Marina", "Mashiro", "Megu", "Michiru", "Midori", "Mika", "Miku",
        "Mimori", "Mine", "Misaki", "Miyako", "Miyu", "Moe", "Momoi", "Mutsuki",
        "Nagisa", "Natsu", "Neru", "Noa", "Nonomi", "Pina", "Reisa", "Rio", "Saki",
        "Saori", "Saya", "Sena", "Serika", "Serina", "Shiroko", "Shizuko", "Shun",
        "Sumire", "Suzumi", "Toki", "Tomoe", "Tsubaki", "Tsukuyo", "Ui", "Utaha",
        "Wakamo", "Yoshimi", "Yuuka", "Yuzu"
    )

    /** Formatted as Kazusa#1234. */
    fun generate(): String {
        val name = names.random()
        return "%s#%04d".format(name, kotlin.random.Random.nextInt(10000))
    }
}
