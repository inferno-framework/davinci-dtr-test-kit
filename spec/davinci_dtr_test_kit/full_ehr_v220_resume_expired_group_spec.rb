require 'davinci_dtr_test_kit/full_ehr/v2.2.0/resume_expired/dtr_full_ehr_workflow_resume_expired_group'
require_relative 'resume_expired_requests_context'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowResumeExpired do # rubocop:disable RSpec/SpecFilePathFormat
  include_context 'with resume expired requests'

  let(:suite_id) { 'dtr_full_ehr_v220' }
  let(:workflow_tag) { 'resume_expired' }
  let(:client_id) { 'resume_expired_group_spec_client_id' }
  let(:inputs) { { client_id: } }
  let(:retrieve_wait) { group_test('dtr_full_ehr_v220_resume_expired_retrieve_wait') }
  let(:save_wait) { group_test('dtr_full_ehr_v220_resume_expired_save_wait') }
  let(:resume_wait) { group_test('dtr_full_ehr_v220_resume_expired_resume_wait') }
  let(:stopped_wait) { group_test('dtr_full_ehr_v220_resume_expired_stopped_wait') }

  def group_test(test_suffix)
    Inferno::Repositories::Tests.new.all.find { |test| test.id.to_s.end_with?(test_suffix) }
  end

  def short_ids(runnables)
    runnables.map { |runnable| runnable.id.to_s.split('-').last }
  end

  def create_result(runnable, result)
    repo_create(:result, test_session_id: test_session.id, runnable: runnable.reference_hash, result:)
  end

  it 'extends the standard group with four steps, without the display attestation, and an Expired group' do
    expect(described_class.superclass).to eq(DaVinciDTRTestKit::DTRFullEHRV220AbstractStandard)
    expect(short_ids(described_class.groups.first.children))
      .to eq(%w[dtr_full_ehr_v220_resume_expired_retrieve_wait
                dtr_full_ehr_v220_resume_expired_save_wait
                dtr_full_ehr_v220_resume_expired_resume_wait
                dtr_full_ehr_v220_resume_expired_stopped_wait])
    expired_group = described_class.groups.find { |group| group.title == 'Expired Questionnaire' }
    expect(short_ids(expired_group.children))
      .to eq(%w[dtr_full_ehr_v220_expiring_questionnaire_retrieved
                dtr_full_ehr_v220_expired_questionnaire_retrieved])
  end

  it 'leaves the abstract standard group with its wait and display attestation' do
    expect(short_ids(DaVinciDTRTestKit::DTRFullEHRV220AbstractStandard.groups.first.children))
      .to eq(%w[dtr_full_ehr_v220_interaction_wait dtr_full_ehr_v220_ui_display_and_interaction])
  end

  it 'returns a static Questionnaire whose canonical url is new for each test run' do
    parameters = DaVinciDTRTestKit::FixtureLoader.instance[described_class.config.options[:qp_response_template_fixture]]
    questionnaire = parameters.parameter.first.resource.entry.map(&:resource).grep(FHIR::Questionnaire).first

    expect(questionnaire.extension.map(&:url)).to_not include(a_string_including('questionnaireAdaptive'))
    expect(questionnaire.url).to end_with('{{inferno-test-run-id}}')
    expect(described_class.config.options[:nq_questionnaire_template_fixture]).to be_nil
  end

  %w[retrieve_wait resume_wait].each do |wait_name|
    it "continues the #{wait_name} on request, with a link to stop waiting and the endpoints" do
      wait_test = public_send(wait_name)
      create_result(save_wait, 'pass')
      retrieved(workflow_tag:)
      expect(wait_test.config.options[:qp_continue_on_request]).to be(true)

      result = run(wait_test, inputs)

      expect(result.result).to eq('wait')
      expect(result.result_message).to include('Inferno continues as soon as it has returned the Questionnaire.')
      expect(result.result_message)
        .to match(%r{\[click here\]\(\S+/resume_fail\?token=#{client_id}&message=The%20tester%20stopped\S+\) })
      expect(result.result_message).to include(') to stop waiting.')
      expect(result.result_message).to include('### Endpoints')
      expect(result.result_message).to_not include('resume_pass')
    end
  end

  { 'save_wait' => false, 'stopped_wait' => true }.each do |wait_name, shows_endpoints|
    it "asks for true or false in the #{wait_name}, #{shows_endpoints ? 'with' : 'without'} the endpoints" do
      create_result(retrieve_wait, 'pass')
      create_result(resume_wait, 'pass')
      retrieved(workflow_tag:)
      resumed(package_response(expires: expiry), workflow_tag:)

      result = run(public_send(wait_name), inputs)

      expect(result.result).to eq('wait')
      expect(result.result_message).to match(%r{\S+/resume_pass\?token=#{client_id}\) if the above statement is})
      expect(result.result_message).to match(%r{\S+/resume_fail\?token=#{client_id}\) if the above statement is})
      expect(result.result_message.include?('### Endpoints')).to be(shows_endpoints)
    end
  end

  it 'lists the log questionnaire errors endpoint in the stopped wait' do
    create_result(resume_wait, 'pass')
    resumed(package_response(expires: expiry), workflow_tag:)

    result = run(stopped_wait, inputs)

    expect(result.result_message).to include('Log Questionnaire Errors Operation:')
    expect(result.result_message).to include('`$log-questionnaire-errors`.')
  end

  %w[save_wait resume_wait].each do |wait_name|
    it "skips the #{wait_name} when no request in the first step got the unexpired Questionnaire" do
      create_result(retrieve_wait, 'pass')
      create_result(save_wait, 'pass')
      retrieved(unchanged_response, workflow_tag:)
      retrieved(package_response(expires: expiry), workflow_tag:)

      result = run(public_send(wait_name), inputs)

      expect(result.result).to eq('skip')
      expect(result.result_message)
        .to eq("Skipped because no $questionnaire-package request made during 'Retrieve the Questionnaire' got " \
               'a Questionnaire that had not expired from Inferno.')
    end
  end

  it 'only counts first-step requests of this group for the save wait' do
    create_result(retrieve_wait, 'pass')
    retrieved

    expect(run(save_wait, inputs).result).to eq('skip')
  end

  it 'skips the stopped wait when no request in the resume step got the expired Questionnaire' do
    create_result(resume_wait, 'pass')
    retrieved(workflow_tag:)
    resumed(unchanged_response, workflow_tag:)
    resumed(package_response, workflow_tag:)

    result = run(stopped_wait, inputs)

    expect(result.result).to eq('skip')
    expect(result.result_message)
      .to eq("Skipped because no $questionnaire-package request made during 'Relaunch DTR from the saved " \
             "QuestionnaireResponse' got an expired Questionnaire from Inferno.")
  end

  it 'expires the Questionnaires from the resume wait on, keeping the expiry time in the stopped wait' do
    expect(resume_wait.config.options[:qp_expire_questionnaires]).to be(true)
    expect(stopped_wait.config.options[:qp_expire_questionnaires]).to eq(:keep)
    [retrieve_wait, save_wait].each do |wait_test|
      expect(wait_test.config.options[:qp_expire_questionnaires]).to be_falsey
    end
  end

  it 'keeps the expired Questionnaires out of the Questionnaire must support tests' do
    expect(described_class.config.options[:dtr_exclude_from_questionnaire_must_support]).to be(true)
  end

  it 'tells the tester not to relaunch DTR during the save step, and tags requests made then' do
    expect(save_wait.config.options[:dtr_sub_workflow_tag]).to eq(DaVinciDTRTestKit::RESUME_DURING_PAUSE_TAG)
    expect(save_wait.config.options[:interaction_attestation][:instructions])
      .to include("Don't relaunch DTR yet")
  end

  it 'tags the requests of each request wait so the two can be told apart' do
    expect(retrieve_wait.config.options[:dtr_sub_workflow_tag]).to eq(DaVinciDTRTestKit::RESUME_BEFORE_PAUSE_TAG)
    expect(resume_wait.config.options[:dtr_sub_workflow_tag]).to eq(DaVinciDTRTestKit::RESUME_AFTER_PAUSE_TAG)
  end

  it 'skips the save wait when the tester stopped waiting for the first request' do
    create_result(retrieve_wait, 'fail')

    result = run(save_wait, inputs)

    expect(result.result).to eq('skip')
    expect(result.result_message)
      .to eq("Skipped because the tester stopped waiting in the previous step, 'Retrieve the Questionnaire'.")
  end

  it 'skips the later waits when the tester attested false to the save wait' do
    create_result(save_wait, 'fail')
    resume_result = run(resume_wait, inputs)

    expect(resume_result.result).to eq('skip')
    expect(resume_result.result_message)
      .to include("'Partially complete and save the Questionnaire', was not completed")

    stopped_result = run(stopped_wait, inputs)

    expect(stopped_result.result).to eq('skip')
    expect(stopped_result.result_message)
      .to include("the previous step, 'Relaunch DTR from the saved QuestionnaireResponse', was skipped.")
  end

  it 'waits in the stopped wait when the expired Questionnaire was returned' do
    create_result(resume_wait, 'pass')
    resumed(package_response(expires: expiry), workflow_tag:)

    expect(run(stopped_wait, inputs).result).to eq('wait')
  end

  it 'links the stopped attestation to spec-123' do
    expect(stopped_wait.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-123'])
  end
end
