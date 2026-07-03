defmodule Resend.Emails.Email do
  @moduledoc """
  Resend Email struct.
  """

  alias Resend.Emails.Attachment
  alias Resend.Emails.Tag
  alias Resend.Util
  alias Resend.Castable

  @behaviour Resend.Castable

  @type t() :: %__MODULE__{
          id: String.t(),
          from: String.t() | nil,
          to: list(String.t()) | nil,
          bcc: list(String.t()) | nil,
          cc: list(String.t()) | nil,
          reply_to: String.t() | nil,
          subject: String.t() | nil,
          headers: map(),
          text: String.t() | nil,
          html: String.t() | nil,
          attachments: list(Attachment.t()) | nil,
          tags: list(Tag.t()) | nil,
          last_event: String.t() | nil,
          scheduled_at: DateTime.t() | nil,
          created_at: DateTime.t() | nil
        }

  @enforce_keys [:id]
  defstruct [
    :id,
    :from,
    :to,
    :bcc,
    :cc,
    :reply_to,
    :subject,
    :headers,
    :text,
    :html,
    :attachments,
    :tags,
    :last_event,
    :scheduled_at,
    :created_at
  ]

  @impl true
  def cast(map) do
    %__MODULE__{
      id: map["id"],
      from: map["from"],
      to: map["to"],
      bcc: map["bcc"],
      cc: map["cc"],
      reply_to: map["reply_to"],
      subject: map["subject"],
      headers: map["headers"],
      text: map["text"],
      html: map["html"],
      attachments: map["attachments"],
      tags: cast_tags(map["tags"]),
      last_event: map["last_event"],
      scheduled_at: Util.parse_iso8601(map["scheduled_at"]),
      created_at: Util.parse_iso8601(map["created_at"])
    }
  end

  defp cast_tags(nil), do: nil
  defp cast_tags(tags), do: Castable.cast_list(Tag, tags)
end
