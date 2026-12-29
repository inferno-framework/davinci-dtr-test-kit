require 'securerandom'
require_relative '../../../urls'

module DaVinciDTRTestKit
  # Shared wait for visual inspection tests, where the tester follows steps in the DTR client and
  # confirms whether it behaved as expected. Each test that includes it is flagged with
  # `flag_as_visual_inspection`, declares the `inspect_true_url` and `inspect_false_url` outputs, skips
  # when there is nothing to inspect, and then calls `wait_for_visual_inspection` with the steps the
  # tester takes and what they confirm by inspecting the DTR client. Testers get 10 minutes, since the
  # steps can involve working through the DTR client.
  module VisualInspection
    include URLs

    VISUAL_INSPECTION_TIMEOUT = 600

    def wait_for_visual_inspection(instructions:, confirm:)
      identifier = SecureRandom.hex(32)
      inspect_true_url = "#{resume_pass_url}?token=#{identifier}"
      inspect_false_url = "#{resume_fail_url}?token=#{identifier}"
      output(inspect_true_url:)
      output(inspect_false_url:)

      wait(
        identifier:,
        timeout: VISUAL_INSPECTION_TIMEOUT,
        message: <<~MESSAGE
          **Visual Inspection**:

          #{instructions.strip}

          Inspect the DTR client and confirm that:
          #{confirm.strip}

          [Click here](#{inspect_true_url}) if the DTR client behaves as expected.

          [Click here](#{inspect_false_url}) if the DTR client does **not** behave as expected.
        MESSAGE
      )
    end
  end
end
