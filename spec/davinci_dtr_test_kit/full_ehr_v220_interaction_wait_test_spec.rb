require 'davinci_dtr_test_kit/full_ehr/v2.2.0/interaction/interaction_wait_test'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220InteractionWaitTest do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:client_id) { 'short_circuit_spec_client_id' }

  let(:valid_qp_template) do
    FHIR::Parameters.new(
      parameter: [
        FHIR::Parameters::Parameter.new(name: 'packagebundle', resource: FHIR::Bundle.new(type: 'collection'))
      ]
    ).to_json
  end
  let(:valid_nq_template) { '[]' }

  # Wired the way DTRFullEHRV220AdditionalQuestionnairesForMS wires the real interaction wait
  # test: a radio input controlling whether the tester is completing Questionnaires this run,
  # plus the two response template inputs.
  let(:test_class) do
    Class.new(described_class) do
      id :short_circuit_interaction_wait_spec_test
      input :complete_questionnaires, type: 'radio', optional: false
      input :qp_template, type: 'textarea', optional: true
      input :nq_template, type: 'textarea', optional: true
      config options: {
        short_circuit_pass_input: 'complete_questionnaires',
        short_circuit_pass_message: 'Tester declined to complete Questionnaires.',
        qp_response_template_input: 'qp_template',
        nq_questionnaire_template_input: 'nq_template'
      }
    end
  end

  # No short_circuit_pass_input configured, matching how the workflow-adaptive group uses
  # this test (no option to decline the interaction).
  let(:always_run_test_class) do
    Class.new(described_class) do
      id :short_circuit_interaction_wait_no_config_spec_test
    end
  end

  before do
    tests_repo = Inferno::Repositories::Tests.new
    [test_class, always_run_test_class].each do |runnable|
      tests_repo.insert(runnable) unless tests_repo.exists?(runnable.id.to_s)
    end

    # The wait message interpolates FHIR base/operation URLs, which need a suite_id to build;
    # these spec subclasses aren't mounted in a real suite tree, so stub it directly.
    allow_any_instance_of(DaVinciDTRTestKit::URLs).to receive(:suite_id).and_return(suite_id)
  end

  describe 'when the tester declines to complete Questionnaires' do
    it 'passes immediately with the configured message and flags downstream tests to pass' do
      scratch = {}
      result = run(test_class, { client_id:, complete_questionnaires: 'false' }, scratch)

      expect(result.result).to eq('pass')
      expect(result.result_message).to eq('Tester declined to complete Questionnaires.')
      expect(scratch[:short_circuit]).to eq(:pass)
    end

    it 'does not validate the (unused) response templates' do
      scratch = {}
      result = run(test_class, {
                     client_id:, complete_questionnaires: 'false', qp_template: 'not json', nq_template: 'not json'
                   }, scratch)

      expect(result.result).to eq('pass')
      expect(scratch[:short_circuit]).to eq(:pass)
    end
  end

  describe 'when the tester chooses to complete Questionnaires' do
    it 'waits for the interaction when the templates are valid' do
      scratch = {}
      result = run(test_class, {
                     client_id:, complete_questionnaires: 'true', qp_template: valid_qp_template,
                     nq_template: valid_nq_template
                   }, scratch)

      expect(result.result).to eq('wait')
      expect(scratch).to_not have_key(:short_circuit)
    end

    it 'fails and flags downstream tests to skip when the $questionnaire-package template is invalid' do
      scratch = {}
      result = run(test_class, {
                     client_id:, complete_questionnaires: 'true', qp_template: 'not json',
                     nq_template: valid_nq_template
                   }, scratch)

      expect(result.result).to eq('fail')
      expect(scratch[:short_circuit]).to eq(:skip)
    end

    it 'fails and flags downstream tests to skip when the $next-question template is invalid' do
      scratch = {}
      result = run(test_class, {
                     client_id:, complete_questionnaires: 'true', qp_template: valid_qp_template,
                     nq_template: 'not json'
                   }, scratch)

      expect(result.result).to eq('fail')
      expect(scratch[:short_circuit]).to eq(:skip)
    end

    it 'fails and flags downstream tests to skip when a template is missing entirely' do
      scratch = {}
      result = run(test_class, { client_id:, complete_questionnaires: 'true' }, scratch)

      expect(result.result).to eq('fail')
      expect(scratch[:short_circuit]).to eq(:skip)
    end
  end

  describe 'when no short_circuit_pass_input is configured' do
    it 'always proceeds to wait for the interaction' do
      result = run(always_run_test_class, { client_id: })
      expect(result.result).to eq('wait')
    end
  end

  describe 'config.options[:interaction_message]' do
    let(:custom_message_test_class) do
      Class.new(described_class) do
        id :interaction_wait_custom_message_spec_test
        config options: {
          interaction_message: "Do these things:\n- **Change** a pre-populated answer\n\n" \
                               "[Continue](%<continuation_url>s) to attest.\n"
        }
      end
    end

    before do
      tests_repo = Inferno::Repositories::Tests.new
      tests_repo.insert(custom_message_test_class) unless tests_repo.exists?(custom_message_test_class.id.to_s)
    end

    it 'replaces everything before the endpoint details with the configured message' do
      result = run(custom_message_test_class, { client_id: })

      expect(result.result).to eq('wait')
      expect(result.result_message).to start_with("Do these things:\n- **Change** a pre-populated answer\n")
      expect(result.result_message).to_not include('Inferno will wait while the tester uses the DTR client')
      expect(result.result_message).to include("\n### Endpoints\n")
    end

    it 'fills in the link to continue' do
      result = run(custom_message_test_class, { client_id: })

      expect(result.result_message).to match(%r{\[Continue\]\(\S+/resume_pass\?token=#{client_id}\) to attest\.})
    end

    it 'uses the standard message, with its link to continue, when no message is configured' do
      result = run(always_run_test_class, { client_id: })

      expect(result.result_message).to start_with('Inferno will wait while the tester uses the DTR client')
      expect(result.result_message).to match(%r{\[Click here\]\(\S+/resume_pass\?token=#{client_id}\)})
      expect(result.result_message).to include("\n### Endpoints\n")
    end

    it 'closes the code span around the FHIR Base URL in the standard message' do
      result = run(always_run_test_class, { client_id: })

      expect(result.result_message).to match(%r{^- FHIR Base: `\S+/fhir`$})
    end

    it 'indents no line by four or more spaces, so no part renders as a code block' do
      [custom_message_test_class, always_run_test_class].each do |test_class|
        result = run(test_class, { client_id: })

        expect(result.result_message.lines.grep(/\A {4,}\S/)).to be_empty
      end
    end
  end

  describe 'config.options[:interaction_attestation]' do
    let(:attestation_test_class) do
      Class.new(described_class) do
        id :interaction_wait_attestation_message_spec_test
        config options: { interaction_attestation: { instructions: "Do these things:\n- Stop the user\n",
                                                     statement: 'the client stopped the user.' } }
      end
    end

    let(:both_messages_test_class) do
      Class.new(described_class) do
        id :interaction_wait_both_messages_spec_test
        config options: { interaction_message: 'Continue [here](%<continuation_url>s).',
                          interaction_attestation: { instructions: 'Do it.', statement: 'it was done.' } }
      end
    end

    before do
      tests_repo = Inferno::Repositories::Tests.new
      [attestation_test_class, both_messages_test_class].each do |runnable|
        tests_repo.insert(runnable) unless tests_repo.exists?(runnable.id.to_s)
      end
    end

    it 'lays out the instructions, statement and true / false links in the standard attestation format' do
      result = run(attestation_test_class, { client_id: })

      expect(result.result).to eq('wait')
      expect(result.result_message).to start_with(
        "Do these things:\n- Stop the user\n\nOnce the above steps have been completed, respond to the following " \
        "statement\nto continue to Inferno's evaluation of the interaction:\n\n" \
        "I attest that the client stopped the user.\n\n"
      )
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_pass\?token=#{client_id}\) if the above statement is \*\*true\*\*\.})
      expect(result.result_message)
        .to match(%r{\[Click here\]\(\S+/resume_fail\?token=#{client_id}\) if the above statement is \*\*false\*\*\.})
      expect(result.result_message).to include("\n### Endpoints\n")
      expect(result.result_message.lines.grep(/\A {4,}\S/)).to be_empty
    end

    def session_outputs
      session_data_repo.get_all_from_session(test_session.id).to_h { |data| [data.name, data.value] }
    end

    it 'outputs only the true and false links shown in the dialog' do
      run(attestation_test_class, { client_id: })

      expect(session_outputs['attest_true_url']).to end_with("/resume_pass?token=#{client_id}")
      expect(session_outputs['attest_false_url']).to end_with("/resume_fail?token=#{client_id}")
      expect(session_outputs).to_not have_key('continuation_url')
    end

    it 'outputs only the continuation link for the continuation pattern' do
      run(always_run_test_class, { client_id: })

      expect(session_outputs['continuation_url']).to end_with("/resume_pass?token=#{client_id}")
      expect(session_outputs).to_not include('attest_true_url', 'attest_false_url')
    end

    it 'outputs the links a custom message names, such as the link to stop waiting' do
      stop_class = Class.new(described_class) do
        id :interaction_wait_stop_link_spec_test
        config options: { interaction_message: 'Wait. [Stop waiting](%<stop_waiting_url>s).' }
      end
      Inferno::Repositories::Tests.new.insert(stop_class)

      result = run(stop_class, { client_id: })

      expect(result.result_message)
        .to match(%r{\[Stop waiting\]\(\S+/resume_fail\?token=#{client_id}&message=The%20tester%20stopped%20\S+\)\.})
      expect(session_outputs['stop_waiting_url']).to include("/resume_fail?token=#{client_id}&message=")
      expect(session_outputs).to_not include('continuation_url', 'attest_true_url', 'attest_false_url')
    end

    it 'leaves out the endpoint details with hide_endpoint_details' do
      hidden_class = Class.new(described_class) do
        id :interaction_wait_hidden_endpoints_spec_test
        config options: { hide_endpoint_details: true,
                          interaction_attestation: { instructions: 'Check it.', statement: 'it was checked.' } }
      end
      Inferno::Repositories::Tests.new.insert(hidden_class)

      result = run(hidden_class, { client_id: })

      expect(result.result).to eq('wait')
      expect(result.result_message).to include('I attest that it was checked.')
      expect(result.result_message).to_not include('### Endpoints')
      expect(result.result_message).to_not include('Authentication and Identification')
    end

    it 'errors when a group sets both message options' do
      result = run(both_messages_test_class, { client_id: })

      expect(result.result).to eq('error')
      expect(result.result_message).to include('not both')
    end
  end

  describe 'config.options[:skip_if_attested_false]' do
    let(:unknown_earlier_wait_test_class) do
      Class.new(described_class) do
        id :skip_if_attested_false_unknown_wait_spec_test
        config options: { skip_if_attested_false: 'no_such_wait' }
      end
    end

    before do
      tests_repo = Inferno::Repositories::Tests.new
      unless tests_repo.exists?(unknown_earlier_wait_test_class.id.to_s)
        tests_repo.insert(unknown_earlier_wait_test_class)
      end
    end

    # Two waits in a group, as in the Resume a Questionnaire group; the second skips after a false
    # attestation to the first. `later_option` is the second wait's skip_if_attested_false value.
    def waits_in_group(group_id, later_option, extra_child: nil)
      base = described_class
      tests_repo = Inferno::Repositories::Tests.new
      %i[earlier_wait later_wait].each do |child_id|
        base_id = :"#{group_id}_#{child_id}_base"
        tests_repo.insert(Class.new(base) { id base_id }) unless tests_repo.exists?(base_id.to_s)
      end
      group = Class.new(Inferno::TestGroup) do
        id group_id
        test from: :"#{group_id}_earlier_wait_base", id: :earlier_wait
        test from: :"#{group_id}_earlier_wait_base", id: extra_child if extra_child
        test from: :"#{group_id}_later_wait_base", id: :later_wait do
          config options: { skip_if_attested_false: later_option }
        end
      end
      groups_repo = Inferno::Repositories::TestGroups.new
      groups_repo.insert(group) unless groups_repo.exists?(group.id.to_s)
      group.tests
    end

    it 'skips after a false attestation when the option is the earlier wait\'s full id' do
      earlier, later = waits_in_group(:skip_full_id_spec_group, 'skip_full_id_spec_group-earlier_wait')
      repo_create(:result, test_session_id: test_session.id, runnable: earlier.reference_hash, result: 'fail')

      expect(run(later, { client_id: }).result).to eq('skip')
    end

    it 'skips when the earlier wait was skipped, and says so' do
      earlier, later = waits_in_group(:skip_after_skip_spec_group, 'earlier_wait')
      repo_create(:result, test_session_id: test_session.id, runnable: earlier.reference_hash, result: 'skip')

      result = run(later, { client_id: })

      expect(result.result).to eq('skip')
      expect(result.result_message).to include("the previous step, '#{earlier.title}', was skipped.")
    end

    it 'says the tester stopped waiting when an earlier wait without an attestation failed' do
      earlier, later = waits_in_group(:skip_after_stop_spec_group, 'earlier_wait')
      repo_create(:result, test_session_id: test_session.id, runnable: earlier.reference_hash, result: 'fail')

      result = run(later, { client_id: })

      expect(result.result).to eq('skip')
      expect(result.result_message).to include('the tester stopped waiting in the previous step')
    end

    it 'waits when the earlier wait passed' do
      earlier, later = waits_in_group(:skip_after_pass_spec_group, 'earlier_wait')
      repo_create(:result, test_session_id: test_session.id, runnable: earlier.reference_hash, result: 'pass')

      expect(run(later, { client_id: }).result).to eq('wait')
    end

    it 'errors with an implementation message when more than one test has the configured id' do
      *, later = waits_in_group(:skip_two_match_spec_group, 'earlier_wait', extra_child: :'copy-earlier_wait')

      result = run(later, { client_id: })

      expect(result.result).to eq('error')
      expect(result.result_message).to include("expected one test in the same group with id 'earlier_wait', found 2")
    end

    it 'errors with an implementation message when no earlier wait has the configured id' do
      result = run(unknown_earlier_wait_test_class, { client_id: })

      expect(result.result).to eq('error')
      expect(result.result_message).to include("expected one test in the same group with id 'no_such_wait', found 0")
    end
  end

  describe 'config.options[:skip_unless_questionnaire_returned]' do
    def wait_after(group_id, earlier_sub_tag:, expired:)
      base_id = :"#{group_id}_wait_base"
      tests_repo = Inferno::Repositories::Tests.new
      tests_repo.insert(Class.new(described_class) { id base_id }) unless tests_repo.exists?(base_id.to_s)
      group = Class.new(Inferno::TestGroup) do
        id group_id
        test from: base_id, id: :earlier_wait do
          config options: { dtr_sub_workflow_tag: earlier_sub_tag }
        end
        test from: base_id, id: :later_wait do
          config options: { skip_unless_questionnaire_returned: { wait: :earlier_wait, expired: } }
        end
      end
      groups_repo = Inferno::Repositories::TestGroups.new
      groups_repo.insert(group) unless groups_repo.exists?(group.id.to_s)
      group.tests.last
    end

    def package_request(sub_tag, expires: nil)
      questionnaire = { resourceType: 'Questionnaire', url: 'http://example.org/Questionnaire/q', status: 'draft' }
      questionnaire[:effectivePeriod] = { end: expires } if expires
      repo_create(
        :request,
        direction: 'incoming',
        url: 'http://example.org/fhir/Questionnaire/$questionnaire-package',
        test_session_id: test_session.id,
        result: repo_create(:result, test_session_id: test_session.id),
        response_body: { resourceType: 'Parameters',
                         parameter: [{ name: 'packagebundle',
                                       resource: { resourceType: 'Bundle', type: 'collection',
                                                   entry: [{ resource: questionnaire }] } }] }.to_json,
        status: 200,
        tags: [DaVinciDTRTestKit::QUESTIONNAIRE_PACKAGE_TAG, sub_tag]
      )
    end

    it 'waits when the earlier wait returned an expired Questionnaire and one is required' do
      later = wait_after(:skip_unless_expired_spec_group, earlier_sub_tag: 'spec_earlier', expired: true)
      package_request('spec_earlier', expires: '2026-12-17T18:00:00.000Z')

      expect(run(later, { client_id: }).result).to eq('wait')
    end

    it 'does not list the earlier wait\'s requests under the waiting test' do
      later = wait_after(:skip_unless_no_listing_spec_group, earlier_sub_tag: 'spec_earlier', expired: true)
      package_request('spec_earlier', expires: '2026-12-17T18:00:00.000Z')

      result = run(later, { client_id: })

      expect(result.result).to eq('wait')
      expect(Inferno::Repositories::Results::Model[result.id].requests).to be_empty
    end

    it 'skips when the only expired Questionnaire was returned during another wait' do
      later = wait_after(:skip_unless_other_wait_spec_group, earlier_sub_tag: 'spec_earlier', expired: true)
      package_request('spec_other', expires: '2026-12-17T18:00:00.000Z')
      package_request('spec_earlier')

      result = run(later, { client_id: })

      expect(result.result).to eq('skip')
      expect(result.result_message).to include('got an expired Questionnaire from Inferno.')
    end

    it 'errors with an implementation message when the earlier wait has no sub workflow tag' do
      later = wait_after(:skip_unless_no_tag_spec_group, earlier_sub_tag: nil, expired: false)

      result = run(later, { client_id: })

      expect(result.result).to eq('error')
      expect(result.result_message).to include('sets no dtr_sub_workflow_tag to find its requests by')
    end
  end
end
