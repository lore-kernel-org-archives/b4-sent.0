From: Andrea Mastellone <artu72@gmail.com>
Date: Thu, 10 Dec 2026 18:11:07 +0100
Subject: [PATCH BlueZ] asha: Unregister endpoint when removing device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-asha-endpoint-unregister-v1-1-8245d288c045@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MWwqDMBAF0K0M99sBE/rMZ5dh6UcwVx0oURItB
 XHvhZ4FnB2VxVgRZEfhx6rNGUFcI+inmEeqJQSBb/3FeddqrFNU5rTMllfdcuFodWXR+/nE/po
 G3nxCI1gKB/v+6yce740dXsfxA8tIifRxAAAA
X-Change-ID: 20261210-asha-endpoint-unregister-954ec7dfe82d
To: linux-bluetooth@vger.kernel.org
Cc: Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Arun Raghavan <arun@asymptotic.io>, Kyle Pepper <cochcoder@proton.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796922667; l=2664;
 i=artu72@gmail.com; s=20261206; h=from:subject:message-id;
 bh=JPR0rSpJ/vu+fynEC3hjkiWcUl9Y734HOZAhPFVo0ZU=;
 b=7ygoaAphzTfigbmMmvV3/3Lvo24VhnJbxFwB4v7kXUdrkvCo67F/wnYczsPE/vNzA1wW6dKxC
 Jjrkvve8zMuAKxAdaWWUJojzdLJfJblgrFjCkrLsgV0MOaHjoEapYIw
X-Developer-Key: i=artu72@gmail.com; a=ed25519;
 pk=jWLAt9/65Fgvz8ecvhTzVp77J6wfTvGJvODuF5MRSTo=
X-Endpoint-Received: by B4 Relay for artu72@gmail.com/20261206 with auth_id=1772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

asha_source_device_remove() frees the ASHA device, but the endpoint and
the transport it registered on D-Bus are only removed by
asha_source_disconnect(). When the service is removed without a
disconnect callback, e.g. when a connected device is blocked
(device_block() calls service_remove() on each service), the D-Bus
objects stay registered with a pointer to the freed device, and the
next GetManagedObjects crashes bluetoothd:

  #0  get_side (bluetoothd + 0xdf0cd)
  #1  append_property
  #2  append_properties
  #3  append_interface
  ...
  #13 get_objects
  #14 process_message

Reproduced with a connected Cochlear Nucleus 7:

  bluetoothctl block <address>
  busctl --system call org.bluez / \
          org.freedesktop.DBus.ObjectManager GetManagedObjects

Unregister the endpoint and destroy the transport in
asha_source_device_remove() as well. If the device was disconnected
first, the endpoint is already gone and this does nothing.

Fixes: c26389c466a0 ("profiles/audio: Add an ASHA plugin")
Assisted-by: Claude:claude-opus-5-5
---
Found while testing a binaural Cochlear Nucleus 7 + Nucleus 8 pair:
blocking one of the connected devices crashed bluetoothd at the next
GetManagedObjects. The same code is in master.

Tested on 5.88 (Fedora 45) with this change: after the block the ASHA
endpoint and transport of that device are gone, GetManagedObjects
works, and after unblock and reconnect both are registered again.
---
 profiles/audio/asha.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/profiles/audio/asha.c b/profiles/audio/asha.c
index c59324848..73f52cf53 100644
--- a/profiles/audio/asha.c
+++ b/profiles/audio/asha.c
@@ -387,6 +387,8 @@ static int asha_source_device_probe(struct btd_service *service)
 	return 0;
 }
 
+static void asha_source_endpoint_unregister(struct bt_asha_device *asha);
+
 static void asha_source_device_remove(struct btd_service *service)
 {
 	struct bt_asha_device *asha_dev;
@@ -403,6 +405,13 @@ static void asha_source_device_remove(struct btd_service *service)
 		return;
 	}
 
+	/* The endpoint and transport are normally unregistered on disconnect,
+	 * but the service can also be removed without a disconnect callback
+	 * (e.g. when the device is blocked), and their D-Bus objects would
+	 * then keep pointing to the freed device.
+	 */
+	asha_source_endpoint_unregister(asha_dev);
+
 	bt_asha_free(asha_dev->asha);
 	g_free(asha_dev);
 }

---
base-commit: 7059c22db485a2586c274a810df6489b011264b6
change-id: 20261210-asha-endpoint-unregister-954ec7dfe82d

Best regards,
-- 
Andrea Mastellone <artu72@gmail.com>

