// core/Lang.js: which language a copied text is in, and which texts are never looked at. Made-up
// sentences only: three per language written in Latin letters, one or two per other script;
// everyday short lines never get another language's tag; short and mixed texts stay unsure; a
// secret, code, a link, a path, a few words, a huge text and a row that is not a text are
// skipped, so they get no tag.
// Run from the plugin root: gjs tests/lang.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const Lang = load("Lang.js");

const latin = {
    "en": ["Please restart the service before you apply the update, otherwise the changes will not take effect.", "We could not find the page you were looking for", "I think this is what they wanted from us"],
    "fr": ["Merci de redémarrer le service avant d'appliquer la mise à jour", "Nous n'avons pas trouvé la page que vous cherchez", "Je pense que c'est ce qu'ils voulaient de nous"],
    "de": ["Bitte starten Sie den Dienst neu, bevor Sie das Update anwenden", "Wir konnten die gesuchte Seite leider nicht finden", "Ich glaube, das ist es, was sie von uns wollten"],
    "es": ["Reinicie el servicio antes de aplicar la actualización, por favor", "No pudimos encontrar la página que estaba buscando", "Creo que esto es lo que ellos querían de nosotros"],
    "it": ["Riavviare il servizio prima di applicare l'aggiornamento, per favore", "Non siamo riusciti a trovare la pagina che stavi cercando", "Penso che questo sia quello che volevano da noi"],
    "pt": ["Reinicie o serviço antes de aplicar a atualização, por favor", "Não conseguimos encontrar a página que você estava procurando", "Acho que isto é o que eles queriam de nós"],
    "nl": ["Start de dienst opnieuw voordat u de update toepast", "We konden de pagina die u zocht niet vinden", "Ik denk dat dit is wat ze van ons wilden"],
    "sv": ["Starta om tjänsten innan du tillämpar uppdateringen, annars gäller inte ändringarna", "Vi kunde inte hitta sidan som du letade efter", "Jag tror att det här är vad de ville ha från oss"],
    "da": ["Genstart tjenesten, før du anvender opdateringen, ellers træder ændringerne ikke i kraft", "Vi kunne ikke finde den side, du ledte efter", "Jeg tror, at det er hvad de ønskede af os"],
    "nb": ["Start tjenesten på nytt før du bruker oppdateringen, ellers trer ikke endringene i kraft", "Vi kunne ikke finne siden du lette etter", "Jeg tror dette er hva de ønsket fra oss"],
    "fi": ["Käynnistä palvelu uudelleen ennen kuin otat päivityksen käyttöön", "Emme löytäneet sivua, jota etsit, mutta se on ehkä siirretty", "Luulen, että tämä on se mitä he halusivat meiltä"],
    "pl": ["Uruchom ponownie usługę, zanim zastosujesz aktualizację, bo zmiany nie zadziałają", "Nie mogliśmy znaleźć strony, której szukasz", "Myślę, że to jest to, czego oni od nas chcieli"],
    "cs": ["Před použitím aktualizace prosím restartujte službu, jinak se změny neprojeví", "Nepodařilo se nám najít stránku, kterou hledáte", "Myslím, že to je to, co od nás chtěli"],
    "ro": ["Reporniți serviciul înainte de a aplica actualizarea, altfel modificările nu au efect", "Nu am putut găsi pagina pe care o căutați", "Cred că asta este ceea ce au vrut de la noi"],
    "tr": ["Güncellemeyi uygulamadan önce lütfen hizmeti yeniden başlatın", "Aradığınız sayfayı bulamadık ama daha sonra tekrar deneyin", "Bence bu onların bizden istediği şey değil"],
    "hu": ["Kérem, indítsa újra a szolgáltatást, mielőtt alkalmazza a frissítést", "Nem találtuk meg az oldalt, amit keresett", "Azt hiszem, ez az, amit tőlünk akartak"],
    "id": ["Silakan mulai ulang layanan sebelum Anda menerapkan pembaruan ini", "Kami tidak dapat menemukan halaman yang Anda cari", "Saya pikir ini adalah apa yang mereka inginkan dari kita"],
    "ca": ["Reinicieu el servei abans d'aplicar l'actualització, si us plau, perquè els canvis tinguin efecte", "No hem pogut trobar la pàgina que esteu buscant", "Crec que això és el que ells volien de nosaltres"]
};
for (const code in latin)
    eq(code + ": three sentences, each identified and tagged", latin[code].map(s => [Lang.identify(s).lang, Lang.tag(s, "text")]), Array(3).fill([code, code]));

// Everyday lines, short and poor in small words: a note, a message, a status line. A wrong tag
// on one puts another language's chip (and a model's download) on the user's own text, so none
// may get one; and English and French, the pair most used, must be recognised nearly always.
const everyday = {
    "fr": ["On se retrouve demain matin devant la gare", "TODO: corriger le bug du menu principal", "Tu peux m'envoyer le fichier quand tu as fini ?", "Rendez-vous à 14h chez le dentiste jeudi", "Acheter du pain, du lait et des œufs", "Merci beaucoup pour ton aide hier soir", "Je serai en retard, ne m'attendez pas", "Installation terminée avec succès, redémarrage requis", "Erreur : connexion refusée par l'hôte distant", "Réunion déplacée à jeudi prochain dans l'après-midi", "Correction d'un plantage à l'ouverture de gros fichiers", "Pense à sortir les poubelles ce soir", "Bonne idée, on fait comme ça alors", "Le colis arrive normalement mardi prochain", "Impossible de charger la page demandée", "Appelle-moi quand tu arrives à la maison", "Ça marche, à tout à l'heure", "Mot de passe oublié ? Cliquez ici pour le réinitialiser", "Voici le lien vers le document partagé", "Salut, tu viens manger avec nous ce midi ?", "Mettre à jour la documentation avant vendredi", "Il fait vraiment trop froid ce matin", "Quelle heure est le train pour Lyon ?", "Ajouter une option pour désactiver les animations", "Aucun résultat trouvé pour cette recherche"],
    "en": ["Installation finished successfully, reboot required", "Error: connection refused by remote host", "Meeting moved to next Thursday afternoon", "Fixed a crash when opening large files", "Thanks a lot, really appreciate it mate", "See you tomorrow morning at the station", "Can you send me the file when you're done?", "TODO: fix the main menu bug", "Buy bread, milk and a dozen eggs", "Sorry, running late, don't wait for me", "Remember to take out the trash tonight", "Sounds good, let's do it that way", "Your package should arrive next Tuesday", "Unable to load the requested page", "Call me when you get home", "Forgot your password? Click here to reset it", "Here is the link to the shared document", "Hey, are you coming to lunch with us today?", "Update the documentation before Friday", "It is really too cold outside this morning", "What time does the train to London leave?", "Add an option to disable animations", "No results found for your search", "Permission denied while writing to disk", "Download complete, click to open folder"],
    "es": ["Nos vemos mañana por la mañana en la estación", "Gracias por tu ayuda de ayer", "Llámame cuando llegues a casa", "Comprar pan, leche y huevos", "Instalación terminada correctamente, reinicio necesario", "Error: conexión rechazada por el servidor remoto", "Vale, entonces lo hacemos así", "Hace demasiado frío esta mañana", "Actualizar la documentación antes del viernes", "No se encontraron resultados para tu búsqueda"],
    "it": ["Ci vediamo domani mattina davanti alla stazione", "Grazie mille per il tuo aiuto di ieri", "Chiamami quando arrivi a casa", "Comprare pane, latte e uova", "Installazione completata, riavvio necessario", "Errore: connessione rifiutata dal server remoto", "Va bene, allora facciamo così", "Fa davvero troppo freddo stamattina", "Aggiornare la documentazione prima di venerdì", "Nessun risultato trovato per la tua ricerca"],
    "de": ["Wir treffen uns morgen früh am Bahnhof", "Vielen Dank für deine Hilfe gestern", "Ruf mich an, wenn du zu Hause bist", "Brot, Milch und Eier kaufen", "Installation erfolgreich abgeschlossen, Neustart erforderlich", "Fehler: Verbindung vom entfernten Rechner abgelehnt", "Alles klar, dann machen wir es so", "Es ist heute Morgen wirklich zu kalt", "Dokumentation vor Freitag aktualisieren", "Keine Ergebnisse für deine Suche gefunden"],
    "pt": ["Vemo-nos amanhã de manhã na estação", "Obrigado pela tua ajuda de ontem", "Liga-me quando chegares a casa", "Comprar pão, leite e ovos", "Instalação concluída com sucesso, reinício necessário", "Erro: ligação recusada pelo servidor remoto", "Está bem, então fazemos assim", "Está mesmo muito frio esta manhã", "Atualizar a documentação antes de sexta-feira", "Nenhum resultado encontrado para a tua pesquisa"],
    "nl": ["We zien elkaar morgenochtend bij het station", "Bedankt voor je hulp gisteren", "Bel me als je thuis bent", "Brood, melk en eieren kopen", "Installatie voltooid, opnieuw opstarten vereist", "Fout: verbinding geweigerd door de externe host", "Prima, dan doen we het zo", "Het is vanochtend echt te koud", "Documentatie bijwerken voor vrijdag", "Geen resultaten gevonden voor je zoekopdracht"]
};
for (const code in everyday)
    eq(code + ": no everyday line gets another language's tag", everyday[code].filter(s => !["", code].includes(Lang.tag(s, "text"))), []);
for (const code of ["en", "fr"])
    eq(code + ": nine everyday lines in ten are tagged", everyday[code].filter(s => Lang.tag(s, "text") === code).length >= everyday[code].length * 0.9, true);
eq("the lines once tagged wrong or not at all", ["On se retrouve demain matin devant la gare", "TODO: corriger le bug du menu principal", "Installation finished successfully, reboot required",
    "Error: connection refused by remote host", "Meeting moved to next Thursday afternoon", "Fixed a crash when opening large files", "Thanks a lot, really appreciate it mate"].map(s => Lang.tag(s, "text")),
   ["fr", "fr", "en", "en", "en", "en", "en"]);
eq("an unsure text in Latin letters still says its best guess; a sure one and another script do not need one", [
    Lang.identify("Comprar pan, leche y huevos").lang, Lang.identify("Comprar pan, leche y huevos").guess, Lang.identify("12345 67890").guess], ["", "es", undefined]);

const scripts = {
    "ru": "Пожалуйста, перезапустите службу перед применением обновления",
    "uk": "Будь ласка, перезапустіть службу перед застосуванням оновлення, інакше зміни не діятимуть",
    "bg": "Моля, рестартирайте услугата, преди да приложите актуализацията, защото няма да работи във всички случаи",
    "el": "Παρακαλώ επανεκκινήστε την υπηρεσία πριν εφαρμόσετε την ενημέρωση",
    "ar": "يرجى إعادة تشغيل الخدمة قبل تطبيق التحديث",
    "fa": "لطفا قبل از اعمال به‌روزرسانی سرویس را دوباره راه‌اندازی کنید چون تغییرات اعمال نمی‌شوند گاهی",
    "ur": "براہ کرم اپ ڈیٹ لاگو کرنے سے پہلے سروس کو دوبارہ شروع کریں",
    "he": "אנא הפעל מחדש את השירות לפני החלת העדכון",
    "hi": "कृपया अपडेट लागू करने से पहले सेवा को पुनः आरंभ करें",
    "bn": "আপডেট প্রয়োগ করার আগে অনুগ্রহ করে পরিষেবাটি পুনরায় চালু করুন",
    "th": "โปรดเริ่มบริการใหม่ก่อนที่คุณจะใช้การอัปเดต",
    "ko": "업데이트를 적용하기 전에 서비스를 다시 시작하십시오",
    "ja": "アップデートを適用する前にサービスを再起動してください",
    "zh": "请在应用更新之前重新启动服务，否则更改将不会生效"
};
eq("a script names its language; a letter tells Persian, Urdu, Ukrainian and Bulgarian apart", Object.keys(scripts).map(code => Lang.tag(scripts[code], "text")), Object.keys(scripts));

eq("Vietnamese: by its own letters, even in a few words; read without its marks (a tesseract without Vietnamese), by its syllables and small words",
   ["Vui lòng khởi động lại dịch vụ trước khi áp dụng bản cập nhật", "Cảm ơn bạn", "Tôi không biết", "Vui long khoi dong lai dich vu truoc khi ap dung ban cap nhat",
    "Tat ca moi ngudi sinh ra déu dudc tu do va binh dang", "va hoa vao bau sang mau Tham, saug ruc hoaug hou som; mat vet rung riuh choi saug m0 do dao doug va khôug thay"].map(t => Lang.identify(t).lang), ["vi", "vi", "vi", "vi", "vi", "vi"]);
eq("English, French and Indonesian of short words are no Vietnamese; nor are two words of it", ["I can go to the top of the hill", "the thing on the bank is long and big", "la nuit on chante tout bas", "yang dan di ke dari ini itu untuk dengan tidak", "Xin chào"].map(t => Lang.vietnamese(t)),
   [false, false, false, false, false]);
// A Vietnamese typeface's specimen as tesseract read it without Vietnamese: a bold n read as u
const bold = "gay wa dem hoa vao bau\n\nhoaug hou sou; mat roi\n\nm0 do dao doug va Joi khoug thay\nboug dang sao mao.";
eq("Vietnamese whose n tesseract read as u (khoug, boug): its last paragraph, and all of it", [...bold.split("\n\n").map(Lang.vietnamese), Lang.identify(bold).lang], [false, false, true, "vi"]);
eq("English words ending in ug or starting with uh stay English", ["we hug a bug and a mug", "uh oh the dog dug a bug", "the bug was dug up by a pug"].map(t => [Lang.vietnamese(t), Lang.identify(t).lang]), [[false, "en"], [false, "en"], [false, "en"]]);
eq("a few words of Japanese, as Live Text reads them on a label, are Japanese", [Lang.identify("保存する").lang, Lang.identify("すべての人間は、生まれながらにして自由であり").lang], ["ja", "ja"]);
eq("too short, or two languages in equal parts: unsure, no tag", [
    Lang.identify("de la").lang, Lang.identify("OK").lang, Lang.identify("").lang, Lang.identify("12345 67890 !!! ???").lang,
    Lang.tag("we are with you nous sommes avec vous", "text"),
    Lang.tag("Привет hello мир world друг friend", "text")], ["", "", "", "", "", ""]);
eq("a link inside a sentence is not read as words", Lang.tag("Nous avons mis la page ici https://example.org/the-of-and-to-in-is-that pour vous", "text"), "fr");

eq("what is never looked at, and why", [
    Lang.skip("ghp_abcdefghijklmnopqrstuvwxyzABCDEFGHIJ is the token you asked for yesterday", "text"),
    Lang.skip("the card is 4242 4242 4242 4242 and it expires soon enough", "text"),
    Lang.skip("def main():\n    for item in items:\n        print(item)\n    return 0", "text"),
    Lang.skip("{\"name\": \"shelf\", \"version\": 2}", "text"),
    Lang.skip("https://example.org/a https://example.org/b see", "text"),
    Lang.skip("/usr/share/doc /etc/fstab and", "text"),
    Lang.skip("just three words", "text"),
    Lang.skip("短い", "text"),
    Lang.skip("x".repeat(200001), "text"),
    Lang.skip("Please restart the service before the update", "link"),
    Lang.skip("Please restart the service before the update", "secret"),
    Lang.skip("Please restart the service before the update", "text")],
   ["secret", "secret", "code", "code", "link", "path", "short", "short", "huge", "kind", "kind", ""]);
eq("a skipped text gets no tag", [
    Lang.tag("ghp_abcdefghijklmnopqrstuvwxyzABCDEFGHIJ is the token you asked for yesterday", "text"),
    Lang.tag("def main():\n    for item in items:\n        print(item)\n    return 0", "text"),
    Lang.tag("just three words", "text"),
    Lang.tag("Please restart the service before the update", "command")], ["", "", "", ""]);

// A line or two of code, which core/Code.js names no language for, is still code
const oneLiners = [
    "if (!user) return res.status(404).send(\"Not found\");",
    "throw new Error(\"The file could not be read from the disk\");",
    "raise ValueError(\"the value must be a positive number, not zero\")",
    "<button class=\"primary\" type=\"submit\">Save all the changes now</button>",
    "property int count: 0 // how many rows are shown in the list",
    "const total = items.reduce((sum, item) => sum + item.price, 0)",
    "if (user.isAdmin) { return this.render(page) }",
    "for item in items: print(item.name, item.price)",
    "def load_all_the_rows(path, limit=100):",
    "return this.items.filter(item => item.visible && !item.deleted)",
    "console.log(\"the server is listening on the port\", port)",
    "let name = user.first_name + \" \" + user.last_name;",
    "from the_package.models import User, Group, Permission",
    "color: Theme.withAlpha(Theme.surfaceText, 0.07)",
    "self.assertEqual(response.status_code, 200, \"the page should load\")",
    "fn read_the_whole_file(path: &str) -> Result<String, Error> {",
    "background-color: var(--the-main-color);\nborder-radius: 4px;"];
eq("a line or two of code is skipped as code, and gets no tag", oneLiners.map(c => [Lang.skip(c, "text"), Lang.tag(c, "text")]), oneLiners.map(() => ["code", ""]));
// An error message, a sentence with brackets, a list and a note about code are still read
const plain = [
    "TypeError: Cannot read properties of undefined (reading 'map')",
    "Error: the connection to the server was refused (os error 111)",
    "The file could not be found; please check the path and try again.",
    "Let me know when you are free this week, and we will talk about it.",
    "We import most of what we sell from the other side of the country",
    "Please restart the service (the one that was installed yesterday) before the update",
    "Remember that the property tax rates: they are rising again this year",
    "Please call the init() function before you start the service, otherwise it will not work.",
    "The meeting is at three; the report is due before the end of the week;\nplease read it before you come, and tell us what you think of it."];
eq("an error message and a sentence with signs in it stay English", plain.map(c => Lang.tag(c, "text")), plain.map(() => "en"));

eq("mine: my language, one never translated, and no language at all", [
    Lang.mine("fr", "fr", []), Lang.mine("en", "fr", ["en", "de"]), Lang.mine("", "fr", []), Lang.mine("en", "fr", []), Lang.mine("en", "fr", null)],
   [true, true, true, false, false]);

const long = latin.en.join(" ").repeat(20).slice(0, 2000);
const from = Date.now();
for (let i = 0; i < 20; i++)
    Lang.identify(long);
eq("2 000 characters are identified in under 5 ms", (Date.now() - from) / 20 < 5, true);
eq("a long text is still English", Lang.identify(long + long + long).lang, "en");

done();
