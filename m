From: Daniel Turull <daniel.turull@ericsson.com>
Date: Mon, 07 Dec 2026 10:24:03 +0100
Subject: [PATCH] contributor-guide/submit-changes.rst: document sending
 patches via B4 Relay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-send-v1-1-4b718c6d2129@ericsson.com>
X-B4-Tracking: v=1; b=H4sIADJ7FmsC/yXMyw5AMBCF4VeRWWsymrrEq4iF1mAsSjqIRLy7Y
 vkl/zkXCAUmgTq5INDBwouPyNIE3NT5kRT30aBRF5nGUlmjhHyvXGE7g2h0XiHEeg008Pk9Ne1
 v2e1MbnvncN8PVZKJbWsAAAA=
X-Change-ID: 20261207-b4-send-c6ba40042580
To: docs@lists.yoctoproject.org
Cc: paul@pbarker.dev, Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635448; l=5638;
 i=daniel.turull@ericsson.com; s=20261207; h=from:subject:message-id;
 bh=c/GDRpaojBFKAibCm129HLLlHgWYaKSGgVHAp0msEY4=;
 b=/LWqMaFlC0DLWKzdgPDds2DK719wR7sj65cKYl4WpoIqNfhLZv+x7UuxbJbd6M1P3/1yQLzEG
 059p+NBr/6WD3yVoKQ++kncePeJzB9HdKdIPcj9MksdBxoPYTO1trKl
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=l8i3k/nkhhRRjA9MQqkvGuAzDX0l+jUmpNHcDq0yc1Q=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261207 with auth_id=1774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Contributors who cannot use git send-email, for example because their
corporate SMTP server is unavailable or alters messages, have no documented
alternative. Add a section on sending patches with b4, using the B4 Relay web
endpoint, based on Paul Barker's Yocto Project Summit presentation. It covers
the main workflow, the web relay setup and the Yocto Project specifics (the
.b4-config files, and --set-presubject for meta-openembedded).

AI-Generated: Uses Kiro CLI
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 documentation/contributor-guide/submit-changes.rst | 116 +++++++++++++++++++++
 1 file changed, 116 insertions(+)

diff --git a/documentation/contributor-guide/submit-changes.rst b/documentation/contributor-guide/submit-changes.rst
index 56e425043..0e43a02c3 100644
--- a/documentation/contributor-guide/submit-changes.rst
+++ b/documentation/contributor-guide/submit-changes.rst
@@ -538,6 +538,122 @@ with ``git send-email``, you can use Git configuration settings.
 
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
+See the `b4 documentation about sending patches
+<https://b4.docs.kernel.org/en/latest/contributor/send.html>`__ for details.
+Paul Barker's `Contributing with b4
+<https://pretalx.com/media/yocto-project-summit-2026-12/question_uploads/q8157-ABF_BDRQ83L.pdf>`__
+presentation at the Yocto Project Summit summarizes the workflow below.
+
+Main Workflow
+-------------
+
+#. *Start a Branch:* Create a new ``b4/<name>`` branch from a reference
+   branch::
+
+      $ b4 prep -n <name> -f <ref-branch>
+
+   If you already work on a branch, enroll it instead::
+
+      $ b4 prep -e <ref-branch>
+
+#. *Commit Your Changes:* Make your changes and commit them on this branch as
+   described in
+   ":ref:`contributor-guide/submit-changes:preparing changes for submission`".
+   ``b4`` sends every commit between the reference branch and the tip of the
+   branch.
+
+#. *Write the Cover Letter:* ``b4`` stores it in an empty commit at the base
+   of your branch::
+
+      $ b4 prep --edit-cover
+
+   If you have a single patch, give the cover letter a title, which ``b4``
+   ignores when sending.
+
+#. *Preview the Patches:* Write the patches to a directory instead of
+   sending them::
+
+      $ b4 send -o <directory>
+
+   To send them to yourself, ignoring the ``To`` and ``Cc`` addresses, use::
+
+      $ b4 send --reflect
+
+#. *Send the Patches:* When you are happy with them, run::
+
+      $ b4 send
+
+   This also tags the sent series under ``sent/``, records its ``Message-ID``
+   and bumps the series version.
+
+#. *Revise the Patches:* Edit your branch, describe the changes since the
+   previous version in the cover letter with ``b4 prep --edit-cover``, and
+   review them with ``b4 prep --compare-to v1``. Then run ``b4 send`` again:
+   ``b4`` automatically updates the subject to ``[PATCH v2]``,
+   ``[PATCH v3]`` and so on.
+
+#. *Clean Up:* After the maintainers merge the series or you abandon it,
+   delete the branch and
+   its ``sent/`` tags::
+
+      $ b4 prep --cleanup b4/<name>
+
+Setting up the Web Relay
+------------------------
+
+The web relay requires you to address the patches to at least one mailing
+list archived on https://lore.kernel.org. ``b4`` uses the web relay when you
+set ``b4.send-endpoint-web`` and no ``sendemail.*`` Git settings::
+
+   $ git config --global b4.send-endpoint-web https://lkml.kernel.org/_b4_submit
+
+You also need to register a signing key and your email address once:
+
+#. Generate a signing key, and add the configuration fragment it prints to
+   your ``~/.gitconfig`` file::
+
+      $ patatt genkey
+
+#. Request a verification token, which ``b4`` sends to your email address, and
+   then confirm it::
+
+      $ b4 send --web-auth-new
+      $ b4 send --web-auth-verify <token>
+
+If you configured ``sendemail.*`` for ``git send-email``, ``b4 send`` uses it
+by default. Use ``b4 send --use-web-endpoint`` to force the web relay.
+
+Yocto Project Specifics
+-----------------------
+
+Repositories such as ``bitbake``, ``openembedded-core``, ``meta-yocto`` and
+``yocto-docs`` have a ``.b4-config`` file at their top level, which sets the
+mailing list for your patches. You do not need to pass the ``--to`` option for
+these repositories.
+
+For :oe_git:`meta-openembedded </meta-openembedded/>`, set the layer name as
+the subject prefix, to get subjects such as
+``[meta-oe][PATCH]``::
+
+   $ b4 prep --set-presubject "[meta-oe]"
+
+.. note::
+
+   The ``--set-presubject`` option requires ``b4`` 0.15 or later.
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

