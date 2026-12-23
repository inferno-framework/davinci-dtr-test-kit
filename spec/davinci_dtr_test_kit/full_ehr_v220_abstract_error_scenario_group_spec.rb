require 'davinci_dtr_test_kit/full_ehr/v2.2.0/dtr_full_ehr_abstract_error_scenario_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/cql_error/dtr_full_ehr_workflow_cql_error_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/no_steady_state/dtr_full_ehr_workflow_no_steady_state_group'
require 'davinci_dtr_test_kit/full_ehr/v2.2.0/dtr_full_ehr_suite'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220AbstractErrorScenario do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:shared_options) { { qp_single_use: true, dtr_exclude_from_questionnaire_must_support: true } }
  let(:rendering_test_ids) do
    ['dtr_full_ehr_v220_ui_display_and_interaction', 'dtr_full_ehr_v220_adaptive_questionnaires_completed']
  end

  def all_tests(runnable)
    runnable.tests + runnable.groups.flat_map { |group| all_tests(group) }
  end

  def test_ids(runnable)
    all_tests(runnable).map { |test| test.id.to_s }
  end

  it 'builds on the standard adaptive group' do
    expect(described_class.superclass).to eq(DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive)
    expect(described_class.groups.map(&:title))
      .to eq(['Interaction', '$questionnaire-package', '$next-question', '$log-questionnaire-errors'])
  end

  it 'returns one package, and leaves the Questionnaire out of Must Support coverage' do
    expect(described_class.config.options).to include(shared_options)
  end

  it 'removes the rendering attestation and the completion check, which need a completed form' do
    adaptive_test_ids = test_ids(DaVinciDTRTestKit::DTRFullEHRV220AbstractAdaptive)

    rendering_test_ids.each do |rendering_test_id|
      expect(test_ids(described_class)).to_not include(a_string_ending_with(rendering_test_id))
      expect(adaptive_test_ids).to include(a_string_ending_with(rendering_test_id))
    end
  end

  it 'checks the logged request and asks the tester to attest that it contains no PHI' do
    expect(described_class.groups.last.tests.map { |test| test.id.to_s.split('-').last })
      .to eq(['dtr_full_ehr_v220_log_errors_request_validation', 'dtr_full_ehr_v220_log_errors_no_phi_attestation'])
  end

  it 'is used by all the error scenarios, which share its options and the no PHI attestation' do
    [DaVinciDTRTestKit::DTRFullEHRV220WorkflowCQLError, DaVinciDTRTestKit::DTRFullEHRV220WorkflowCQLPrepopulationError,
     DaVinciDTRTestKit::DTRFullEHRV220WorkflowNoSteadyState]
      .each do |scenario|
        expect(scenario.superclass).to eq(described_class)
        expect(scenario.config.options).to include(shared_options)
        expect(test_ids(scenario)).to include(a_string_ending_with('dtr_full_ehr_v220_log_errors_no_phi_attestation'))
      end
  end
end
