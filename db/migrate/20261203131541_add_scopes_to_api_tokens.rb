class AddScopesToApiTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :api_tokens, :scopes, :string,
      array: true,
      default: [ "read" ],
      null: false

    add_check_constraint :api_tokens,
      "cardinality(scopes) > 0 AND " \
      "scopes <@ ARRAY['read', 'write']::varchar[] AND " \
      "array_position(scopes, NULL) IS NULL",
      name: "api_tokens_scopes_check"
  end
end
