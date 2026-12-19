From: Petr Hodina <petr.hodina@protonmail.com>
Subject: [PATCH v3 00/19] expo: Add menu section headers, wrap-around and
 colour control
Date: Sat, 19 Dec 2026 10:59:18 +0100
Message-Id: <20261219-b4-expo-colours-v3-0-c48543035f45@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XNSw6CMBgE4KuQrq2hFVpw5T2Miz5+pAYoaaHBE
 O5uiwsXxOUkM9+syIMz4NE1W5GDYLyxQwyXU4ZUK4YnYKNjRjSnjOSEY1lgWEaLle3s7DwGJYU
 uGy21ECiuRgeNWXbx/vhmP8sXqCkxqdEaP1n33i8DSb3/eiA4xwWvhcoZcFbQ2+jsZIdemO6sb
 I/SRaA/hJLyiNCIEKgp8EpUXLMDsm3bBzI2TMEKAQAA
X-Change-ID: 20261017-b4-expo-colours-ecbad5fdbdaa
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Alexander Martinz <amartinz@shiftphones.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, Simon Glass <sjg@chromium.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797674365; l=3682;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=RQl7U0vEt3fmnvU1f3phpgJe3+zrarQWm0nt95r7Vw0=;
 b=qP5Qipegp+hRJOC4QkYKUYh3xCGHoiWi29UDkOZaww+UcFELkjkTyZLE8hCH/qwSd8yuAIt4v
 vi3NZWvq0ZgCK7p9/0BJbpUxVvu/LXUhDgOp86DQGFK2sq2GSYoJGoW
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series extends expo with a few things a menu-driven UI needs:
- section headers in menus
- optional wrap-around when moving past the first or last item
- control over colours

Colours can be set for the background, the highlight, boxes and text objects
including RGB values via a new video_rgb_to_colour() helper.

Each change is opt-in and leaves existing behaviour unchanged, and each
comes with a unit test in test/boot/expo.c. Drawing and layout also follow
the rotation of the display, and the new calls are described in
doc/develop/expo.rst.

These are prerequisites for the phone boot menu which I sent earlier and am
currently refactoring to use expo. So it's split out here to ease review:

https://lore.kernel.org/all/NlOWu7YfEood1y_dXWzpWRLsMbAPbeVaGxRJ2tfzoYVnA_cNMxZgfBlUX3nZMgiuOPjZanYAWFkYQjn14S487oMfoRpmTcAaiNKg7jcWf08=@protonmail.com/

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Changes in v3:
- maintainers: add an EXPO entry covering the core expo code, builder,
  scenes, tests and documentation, adding myself as maintainer
- Link to v2: https://patch.msgid.link/20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com

Changes in v2:
- Put the menu patches first, then the colour patches
- Add video_rgb_to_colour() taking 0xRRGGBB, so no separate helper is needed
- Use vidconsole_push_colour() for text and highlight colours
- Use a single colour type and value for text, instead of two flags
- Add menu_step() in the headers patch, reject a key ID on a header
- Test the framebuffer contents and add tests for the text colour
- Only touch the video device's background when expo has one set
- Describe the colour calls in expo.rst
- Add a patch so that boxes and highlight bars follow the display
  rotation as on a landscape panel used as a portrait screen
- Test that the layout uses the rotated display size
- Check memory use in the background colour test
- Link to v1: https://patch.msgid.link/20261017-b4-expo-colours-v1-0-479ac06e7642@protonmail.com

---
Petr Hodina (19):
      expo: Add section headers to menus
      test: expo: Add a test for menu section headers
      expo: Allow menus to wrap around
      test: expo: Test menu wrap-around
      video: Add video_rgb_to_colour()
      expo: Allow a text object to have its own colour
      test: expo: Test a text object with its own colour
      expo: Allow a text object to have an RGB colour
      test: expo: Test a text object with an RGB colour
      expo: Allow a box to have its own colour
      test: expo: Test a box with its own colour
      expo: Allow the highlight colours to be set
      test: expo: Test setting the highlight colours
      expo: Allow the background colour to be set
      test: expo: Test setting the background colour
      expo: Take the display rotation into account when drawing
      test: expo: Test the layout with a rotated display
      doc: expo: Describe the colour calls
      maintainers: Add EXPO entry

 MAINTAINERS                  |  11 +
 boot/expo.c                  |  49 +++-
 boot/scene.c                 | 129 ++++++++++-
 boot/scene_menu.c            |  75 ++++++-
 doc/develop/expo.rst         |  28 +++
 drivers/video/video-uclass.c |  32 +--
 include/expo.h               | 114 ++++++++++
 include/video.h              |  10 +
 test/boot/expo.c             | 518 +++++++++++++++++++++++++++++++++++++++++++
 9 files changed, 926 insertions(+), 40 deletions(-)
---
base-commit: 673981ba9307e7b48ff1ee7882535c1cc86cf49a
change-id: 20261017-b4-expo-colours-ecbad5fdbdaa

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

