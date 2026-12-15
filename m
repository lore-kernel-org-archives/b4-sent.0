From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:41 +0100
Subject: [PATCH v2 18/18] doc: expo: Describe the colour calls
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-18-1e92e78a87d6@protonmail.com>
References: <20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com>
In-Reply-To: <20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, Simon Glass <sjg@chromium.org>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Alexander Martinz <amartinz@shiftphones.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=1922;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=Gjj0fGrm+3ZLIo+srP3ise6v1d8Gm3rRT7UNabrXOtk=;
 b=fWxWTklvQkDlEUc8pP/n9dtHUd2FxJmaY4PoocQJgnJzNtmSdrbqg3culOKNGhUnLGPf803YN
 ChMlZUOrr6QAmU9ljcXZOB56ub0wxAWYdmvLHwNW4Jvo4V7uk2U8fiq
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a short paragraph on the calls which set colours for:
- text objects
- boxes
- the highlight bar
- the background

Also note the TrueType console only supports black and white text.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 doc/develop/expo.rst | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/doc/develop/expo.rst b/doc/develop/expo.rst
index 413a0192458..3a2b4691fb7 100644
--- a/doc/develop/expo.rst
+++ b/doc/develop/expo.rst
@@ -75,6 +75,26 @@ A `textline object` contains a label and an editable string.
 
 A `box object` is a rectangle with a given line width. It is not filled.
 
+By default objects are drawn in the video device's colours. The following calls
+change that.
+
+Colours are given as 0xRRGGBB except where a console colour is used:
+
+- `scene_txt_set_colour()` draws a text object in one of the sixteen console
+  colours and `scene_txt_set_rgb()` in any colour. The colour is not used while
+  the text is highlighted.
+- `scene_box_set_rgb()` draws a box in a given colour. A box which is no taller
+  than its line width is a solid line which makes a horizontal rule.
+- `expo_set_highlight_rgb()` sets the colour of the highlight bar and of the
+  text on it while a menu item is selected.
+- `expo_set_bg_rgb()` sets the colour the display is cleared to, which is also
+  the background of text. It stays in effect for the life of the expo.
+
+The colours are converted for the display with `video_rgb_to_colour()`.
+
+Note that the TrueType console only supports black and white text, so colours
+only have an effect on text with a bitmap-font console.
+
 All components have a name. This is mostly for debugging, so it is easy to see
 what object is referred to, although the name is also used for saving values.
 Of course the ID numbers can help as well, but they are less easy to

-- 
2.56.1

