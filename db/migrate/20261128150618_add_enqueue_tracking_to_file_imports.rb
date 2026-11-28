class AddEnqueueTrackingToFileImports < ActiveRecord::Migration[8.1]
  def change
    add_column :file_imports, :last_enqueued_at, :datetime

    add_column :file_imports, :reconciliation_attempts,
      :integer, default: 0, null: false

    add_check_constraint :file_imports,
      "reconciliation_attempts >= 0",
      name: "file_imports_reconciliation_attempts_positive"
  end
end
