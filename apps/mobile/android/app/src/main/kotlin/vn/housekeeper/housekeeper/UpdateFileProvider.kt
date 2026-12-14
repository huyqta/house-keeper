package vn.housekeeper.housekeeper

import androidx.core.content.FileProvider

/**
 * Shares downloaded update APKs (cache/updates/) with the system installer.
 * Its own class so it never clashes with a plugin's FileProvider entry.
 */
class UpdateFileProvider : FileProvider()
