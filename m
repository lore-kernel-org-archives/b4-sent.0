From: Daniel Turull <daniel.turull@ericsson.com>
Date: Fri, 11 Dec 2026 11:19:17 +0100
Subject: [PATCH v3] contributor-guide/submit-changes.rst: document sending
 patches via B4 Relay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-send-v3-1-324103733d2a@ericsson.com>
X-B4-Tracking: v=1; b=H4sIACXOG2sC/3WOzQ7CIBAGX8VwFgNb3FZPvofxUH60mAiGrUTT9
 N2FetN4/JKZ2Z0YueQdsf1qYsllTz6GMpr1ipmhDxfHvS2bgQCUIFquFScXLDeoeyWEgm0nWKH
 vyZ39cykdT59ND311Zqx6JQZPY0yv5VSWlfutZsklV7qVnUELEnaH8p4himFj4o3VcIY/KhRVt
 BYbUBZR4pc6z/MbbRiYfu4AAAA=
X-Change-ID: 20261207-b4-send-c6ba40042580
To: docs@lists.yoctoproject.org
Cc: paul@pbarker.dev, Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796984359; l=6583;
 i=daniel.turull@ericsson.com; s=20261207; h=from:subject:message-id;
 bh=k9kdwRjcb5lnLwFsVu3WzEMcuZktXGyPZMm0pNhzwX8=;
 b=RUgzC+VaylGMN9nfDMAi57b7z2/2MaoAs/eI8/uS2uynBersiwFPRw93lE4KXVI0msLqTN7nj
 a8R+C6zgiSsAE0U8f3wRXb0yLpDiaYXI34gzqzQ5m0VP7tr/kILtp+W
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=l8i3k/nkhhRRjA9MQqkvGuAzDX0l+jUmpNHcDq0yc1Q=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261207 with auth_id=1774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Contributors who cannot use git send-email, for example because their
corporate SMTP server is unavailable or alters messages, have no documented
alternative. Add a section pointing to the b4 documentation and to Paul
Barker's Yocto Project Summit presentation, and describing the Yocto Project
specifics: the .b4-config files, and --set-presubject (or --set-prefixes for
older b4 versions) for meta-openembedded.

AI-Generated: Uses Kiro CLI
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Changes in v3:
- Make clear that the subject prefix is the name of the layer the patch is                                                                                                                                                                            
    for, not always meta-oe: use layer-name as the general form, with                                                                                                                                                                                   
    meta-python and meta-networking as examples, as suggested by Antonin.                                                                                                                                                                               
- Link to v2: https://patch.msgid.link/20261207-b4-send-v2-1-07d6324d6616@ericsson.com

Changes in v2:
- Link to v1: https://patch.msgid.link/20261207-b4-send-v1-1-4b718c6d2129@ericsson.com
- Replace the main workflow and the web relay setup with links to the b4                                                                                                                                                                              
  documentation, as suggested by Antonin.                                                                                                                                                                                                             
- Mention that the .b4-config files may already set the subject prefixes.                                                                                                                                                                             
- Document --set-prefixes as the alternative to --set-presubject for b4                                                                                                                                                                               
  older than 0.15.                                                                                                                                                                                                                                    
- Note that format.subjectprefix does not work with b4 and link to the b4                                                                                                                                                                             
  configuration documentation for send-presubject. put the changes in the correct place, so b4 sends it correctly.
---
 documentation/contributor-guide/submit-changes.rst | 56 ++++++++++++++++++++++
 1 file changed, 56 insertions(+)

diff --git a/documentation/contributor-guide/submit-changes.rst b/documentation/contributor-guide/submit-changes.rst
index 56e425043..4326317b6 100644
--- a/documentation/contributor-guide/submit-changes.rst
+++ b/documentation/contributor-guide/submit-changes.rst
@@ -538,6 +538,62 @@ with ``git send-email``, you can use Git configuration settings.
 
       $ git config --local format.subjectprefix "meta-something][PATCH"
 
+Sending the Patches via B4 Relay
+================================
+
+If you cannot use ``git send-email`` because no SMTP server is available to
+you, or because your mail server alters outgoing messages (re-wrapping lines
+or adding disclaimer footers), you can use
+`b4 <https://b4.docs.kernel.org/>`__ instead. Besides managing cover letters,
+recipients, subject prefixes and series versions, ``b4`` can send patches over
+HTTPS through the `B4 Relay` web endpoint run by kernel.org.
+
+See the b4 documentation to
+`prepare your patch series
+<https://b4.docs.kernel.org/en/latest/contributor/prep.html>`__ and to
+`authenticate with the web submission endpoint
+<https://b4.docs.kernel.org/en/latest/contributor/send.html#authenticating-with-the-web-submission-endpoint>`__.
+Paul Barker's `Contributing with b4
+<https://pretalx.com/media/yocto-project-summit-2026-12/question_uploads/q8157-ABF_BDRQ83L.pdf>`__
+presentation at the Yocto Project Summit summarizes the workflow.
+
+Yocto Project Specifics
+-----------------------
+
+Repositories such as ``bitbake``, ``openembedded-core``, ``meta-yocto`` and
+``yocto-docs`` have a ``.b4-config`` file at their top level, which sets the
+mailing list for your patches, and possibly the subject prefixes. You do not
+need to pass the ``--to`` option or set the prefixes again for these
+repositories.
+
+For other layers, such as the ones in
+:oe_git:`meta-openembedded </meta-openembedded/>`, set the name of the layer
+you are patching as the subject prefix, and follow the contribution guidelines
+of that layer. The general form is::
+
+   $ b4 prep --set-presubject "[layer-name]"
+
+This gives subjects such as ``[layer-name][PATCH]``. For example, use
+``[meta-python]`` for a patch to ``meta-openembedded/meta-python``, or
+``[meta-networking]`` for a patch to ``meta-openembedded/meta-networking``::
+
+   $ b4 prep --set-presubject "[meta-python]"
+   $ b4 prep --set-presubject "[meta-networking]"
+
+The ``format.subjectprefix`` Git option mentioned above does not work with
+``b4``. See the `b4 configuration documentation
+<https://b4.docs.kernel.org/en/latest/config.html#term-b4.send-presubject>`__
+for the ``send-presubject`` setting, which you can add to a ``.b4-config`` file.
+
+.. note::
+
+   The ``--set-presubject`` option requires ``b4`` 0.15 or later. With an
+   older ``b4``, use ``b4 prep --set-prefixes layer-name`` instead, which gives
+   subjects such as ``[PATCH layer-name]``.
+
+Before sending to the mailing list for the first time, run ``b4 send --reflect``
+to check the result in your mailbox.
+
 Using Scripts to Push a Change Upstream and Request a Pull
 ==========================================================
 

---
base-commit: 4b719f8868b343ec7e65c6a35c1c3e2e49b6eccd
change-id: 20261207-b4-send-c6ba40042580

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

