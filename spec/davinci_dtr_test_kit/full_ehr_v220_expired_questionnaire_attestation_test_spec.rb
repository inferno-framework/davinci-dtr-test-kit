require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/expired_questionnaire_attestation_test'
require_relative 'resume_expired_spec_helpers'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220ExpiredQuestionnaireAttestationTest do # rubocop:disable RSpec/SpecFilePathFormat
  include ResumeExpiredSpecHelpers

  let(:suite_id) { 'dtr_full_ehr_v220' }

  it 'waits for the tester to attest to the notification and the stopped status' do
    create_expiring_response

    result = run(described_class)

    expect(result.result).to eq('wait')
    expect(result.result_message).to include('told the user that the Questionnaire had expired and that the content ' \
                                             "previously recorded\n  for it had expired")
    expect(result.result_message).to include('changed the status of the saved QuestionnaireResponse to `stopped`')
    expect(result.result_message).to match(%r{\[Click here\]\(\S+/resume_pass\?token=\h+\) if the above statement is})
    expect(result.result_message).to match(%r{\[Click here\]\(\S+/resume_fail\?token=\h+\) if the above statement is})
  end

  it 'does not render the attestation as a markdown code block' do
    create_expiring_response

    expect(run(described_class).result_message.lines.grep(/\A {4,}\S/)).to be_empty
  end

  it 'skips when Inferno never returned an expired Questionnaire, so there was nothing to notify about' do
    result = run(described_class)

    expect(result.result).to eq('skip')
    expect(result.result_message).to start_with('Inferno did not return an expired Questionnaire after the pause.')
  end

  it 'verifies spec-123' do
    expect(described_class.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-123'])
  end
end
