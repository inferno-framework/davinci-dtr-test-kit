require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220QuestionnairePackageOrderTest < Inferno::Test
    include QuestionnaireHelper

    # The resource types that the QuestionnaireResponse context extension (qr-context) can reference.
    CONTEXT_RESOURCE_TYPES = %w[DeviceRequest MedicationRequest NutritionOrder ServiceRequest Encounter
                                Appointment].freeze

    id :dtr_full_ehr_v220_coverage_information_qp_order
    title 'Client launched DTR for an order'
    description %(
      This scenario requires DTR to be launched for an order: Inferno links the order to the
      QuestionnaireResponse in its [context](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-dtr-questionnaireresponse-definitions.html#QuestionnaireResponse.extension:context)
      extension, so that the client can associate the coverage information Inferno returns with it. The
      `order` parameter is must support in the
      [`$questionnaire-package` input parameters](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/StructureDefinition-dtr-qpackage-input-parameters.html).

      This test checks that at least one `$questionnaire-package` request made during this group included,
      in the `order` parameter, a resource that the `context` extension can reference: a
      #{CONTEXT_RESOURCE_TYPES[..-2].join(', ')}, or #{CONTEXT_RESOURCE_TYPES.last} with an id. Inferno
      returns its Coverage Information Questionnaire only for such requests. Only requests that got a
      successful (HTTP 200) response are counted, such as the response that explains an order is needed,
      but not one rejected because its access token expired.
    )

    def target_tags
      tags = [QUESTIONNAIRE_PACKAGE_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?

      tags
    end

    run do
      requests = load_tagged_requests(*target_tags).select { |request| request.status == 200 }
      skip_if requests.blank?,
              'A $questionnaire-package request with a successful response must be made prior to running this test.'

      orders = requested_orders(requests)
      assert orders.present?,
             'No $questionnaire-package request included an `order` parameter. Launch DTR for an order, such ' \
             'as a DeviceRequest, MedicationRequest, NutritionOrder, or ServiceRequest.'

      linkable_orders = orders.select { |order| context_resource?(order) }
      requested = orders.map { |order| order_display(order) }.uniq.join(', ')
      assert linkable_orders.present?,
             "The $questionnaire-package request(s) included #{requested} in the `order` parameter, but none " \
             'that the QuestionnaireResponse `context` extension can reference: a ' \
             "#{CONTEXT_RESOURCE_TYPES.join(', ')} with an id."

      linked = linkable_orders.map { |order| order_display(order) }.uniq.join(', ')
      pass "The $questionnaire-package request(s) included #{linked} in the `order` parameter."
    end

    def requested_orders(requests)
      parsed_operation_bodies(requests, body: :request_body).flat_map do |_request, request_body|
        next [] unless request_body.is_a?(FHIR::Parameters)

        request_body.parameter.select { |parameter| parameter.name == 'order' }.filter_map(&:resource)
      end
    end

    def context_resource?(order)
      CONTEXT_RESOURCE_TYPES.include?(order.resourceType) && order.id.present?
    end

    def order_display(order)
      order.id.present? ? "#{order.resourceType}/#{order.id}" : "a #{order.resourceType} with no id"
    end
  end
end
