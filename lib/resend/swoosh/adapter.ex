defmodule Resend.Swoosh.Adapter do
  @moduledoc """
  Adapter module to configure Swoosh to send emails via Resend.

  Using this adapter, we can configure a new Phoenix application to send mail
  via Resend by default. If the project generated authentication with `phx.gen.auth`,
  then all auth communication will work with Resend out of the box.

  To configure your Mailer, specify the adapter and a Resend API key:

  ```ex
  config :my_app, MyApp.Mailer,
    adapter: Resend.Swoosh.Adapter,
    api_key: "re_1234567"
  ```

  If you're configuring your app for production, configure your adapter in `prod.exs`, and
  your API key from the environment in `runtime.exs`:

  ```ex
  # prod.exs
  config :my_app, MyApp.Mailer, adapter: Resend.Swoosh.Adapter
  ```

  ```ex
  # runtime.exs
  config :my_app, MyApp.Mailer, api_key: "re_1234567"
  ```

  And just like that, you should be all set to send emails with Resend!

  ## Provider options

  Resend-specific fields can be set with `Swoosh.Email.put_provider_option/3`:

    * `:template` - map with `:id` and optional `:variables`, to send with a Resend template.
      When using a template, `html_body` and `text_body` can be omitted.
    * `:tags` - list of tags, e.g. `[%{name: "category", value: "welcome"}]`
    * `:scheduled_at` - schedule delivery (ISO 8601 string or natural language, e.g. `"in 1 hour"`)
    * `:topic_id` - topic ID for subscription-based sending

  ```ex
  import Swoosh.Email

  new()
  |> from({"Acme", "onboarding@example.com"})
  |> to("user@example.com")
  |> put_provider_option(:template, %{
    id: "order-confirmation",
    variables: %{PRODUCT: "Vintage Macintosh", PRICE: 499}
  })
  |> MyApp.Mailer.deliver()
  ```
  """

  @provider_options [:template, :tags, :scheduled_at, :topic_id]

  @behaviour Swoosh.Adapter

  @impl true
  def deliver(%Swoosh.Email{} = email, config) do
    provider_options = Map.take(email.provider_options, @provider_options)

    Resend.Emails.send(Resend.client(config), %{
      subject: email.subject,
      from: format_sender(email.from),
      to: format_recipients(email.to),
      bcc: format_recipients(email.bcc),
      cc: format_recipients(email.cc),
      reply_to: format_recipients(email.reply_to),
      headers: email.headers,
      html: email.html_body,
      text: email.text_body,
      attachments: format_attachments(email.attachments),
      template: provider_options[:template],
      tags: provider_options[:tags],
      scheduled_at: provider_options[:scheduled_at],
      topic_id: provider_options[:topic_id]
    })
  end

  @impl true
  def deliver_many(list, config) do
    Enum.reduce_while(list, {:ok, []}, fn email, {:ok, acc} ->
      case deliver(email, config) do
        {:ok, email} ->
          {:cont, {:ok, acc ++ [email]}}

        {:error, _reason} = error ->
          {:halt, error}
      end
    end)
  end

  @impl true
  def validate_config(config) do
    Resend.validate_config!(config)
    :ok
  end

  defp format_attachment(%Swoosh.Attachment{} = attachment) do
    %Resend.Emails.Attachment{
      content: Swoosh.Attachment.get_content(attachment, :base64),
      content_type: attachment.content_type,
      filename: attachment.filename,
      content_id: attachment.cid
    }
  end

  defp format_attachments(nil), do: nil
  defp format_attachments(attachments), do: Enum.map(attachments, &format_attachment/1)

  defp format_sender(nil), do: nil
  defp format_sender(from) when is_binary(from), do: from
  defp format_sender({"", from}), do: from
  defp format_sender({from_name, from}), do: "#{from_name} <#{from}>"

  defp format_recipients(nil), do: nil
  defp format_recipients(to) when is_binary(to), do: to
  defp format_recipients({_ignore, to}), do: to
  defp format_recipients(xs) when is_list(xs), do: Enum.map(xs, &format_recipients/1)
end
